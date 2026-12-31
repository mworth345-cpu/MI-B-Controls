#include "VideoDecoder.hpp"

#include <algorithm>
#include <cmath>
#include <cstring>

extern "C"
{
	#include <libavcodec/avcodec.h>
	#include <libavformat/avformat.h>
	#include <libavutil/channel_layout.h>
	#include <libavutil/display.h>
	#include <libavutil/opt.h>
	#include <libswresample/swresample.h>
	#include <libswscale/swscale.h>
}

#define VIDEO_PICTURE_QUEUE		4		// Converted pictures kept ready
#define VIDEO_THREADS			2		// Keep cores free for the viewport
#define AUDIO_QUEUE_SECONDS		0.4
#define AUDIO_START_SECONDS		0.1
#define AUDIO_BUFFER_SAMPLES	2048
#define AUDIO_BUFFERS			32

namespace CppProject
{
	VideoDecoder::~VideoDecoder()
	{
		if (thread.joinable())
		{
			{
				std::lock_guard<std::mutex> lock(mutex);
				quit = true;
			}
			wake.notify_all();
			thread.join();
		}

		ClearPackets();
		if (alSource)
		{
			ClearAudio();
			alDeleteSources(1, &alSource);
			alDeleteBuffers((ALsizei)freeBuffers.size(), freeBuffers.data());
		}

		sws_freeContext(sws);
		swr_free(&swr);
		av_frame_free(&frame);
		av_frame_free(&heldFrame);
		avcodec_free_context(&videoCodec);
		avcodec_free_context(&audioCodec);
		avformat_close_input(&format);
	}

	static AVCodecContext* OpenCodec(AVStream* stream)
	{
		const AVCodec* codec = avcodec_find_decoder(stream->codecpar->codec_id);
		if (!codec)
			return nullptr;

		AVCodecContext* context = avcodec_alloc_context3(codec);
		if (!context)
			return nullptr;

		context->pkt_timebase = stream->time_base;
		context->thread_count = (codec->type == AVMEDIA_TYPE_VIDEO) ? VIDEO_THREADS : 1;
		if (avcodec_parameters_to_context(context, stream->codecpar) < 0 || avcodec_open2(context, codec, nullptr) < 0)
			avcodec_free_context(&context);

		return context;
	}

	std::string VideoDecoder::Open(const std::string& filename, bool audioSupported)
	{
		if (avformat_open_input(&format, filename.c_str(), nullptr, nullptr) != 0)
			return "videoplayererroropen";

		if (!strstr(format->iformat->name, "mp4") || avformat_find_stream_info(format, nullptr) < 0)
			return "videoplayererrorformat";

		// Find streams, embedded cover images are not video
		for (int i = 0; i < (int)format->nb_streams; i++)
		{
			AVStream* stream = format->streams[i];
			if (stream->codecpar->codec_type == AVMEDIA_TYPE_VIDEO && videoIndex < 0 && !(stream->disposition & AV_DISPOSITION_ATTACHED_PIC))
				videoIndex = i;
			else if (stream->codecpar->codec_type == AVMEDIA_TYPE_AUDIO && audioIndex < 0 && stream->codecpar->codec_id == AV_CODEC_ID_AAC)
				audioIndex = i;
			else
				stream->discard = AVDISCARD_ALL;
		}

		if (videoIndex < 0 || format->streams[videoIndex]->codecpar->codec_id != AV_CODEC_ID_H264)
			return "videoplayererrorformat";

		// Missing when the bundled FFmpeg was not rebuilt with the H.264 decoder
		if (!avcodec_find_decoder(AV_CODEC_ID_H264))
			return "videoplayererrordecoder";

		AVStream* video = format->streams[videoIndex];
		if (!(videoCodec = OpenCodec(video)) || videoCodec->width <= 0 || videoCodec->height <= 0)
			return "videoplayererrorformat";

		// Timing
		if (format->start_time != AV_NOPTS_VALUE)
			startTime = format->start_time / (double)AV_TIME_BASE;
		if (format->duration != AV_NOPTS_VALUE)
			duration = std::max(0.0, format->duration / (double)AV_TIME_BASE);
		AVRational rate = av_guess_frame_rate(format, video, nullptr);
		if (rate.num > 0 && rate.den > 0)
			pictureDuration = 1.0 / av_q2d(rate);

		// Size as displayed, phones store portrait videos rotated
		double aspect = 1.0;
		AVRational pixelAspect = av_guess_sample_aspect_ratio(format, video, nullptr);
		if (pixelAspect.num > 0 && pixelAspect.den > 0)
			aspect = av_q2d(pixelAspect);
		displayWidth = std::max(1, (int)std::lround(videoCodec->width * aspect));
		displayHeight = videoCodec->height;
		if (uint8_t* matrix = av_stream_get_side_data(video, AV_PKT_DATA_DISPLAYMATRIX, nullptr))
		{
			double angle = av_display_rotation_get((const int32_t*)matrix);
			if (!std::isnan(angle))
				rotation = (((int)std::lround(-angle / 90.0) % 4) + 4) % 4; // Clockwise quarter turns
		}
		if (rotation % 2)
			std::swap(displayWidth, displayHeight);

		// Sound, the video is shown silently if this fails
		if (audioIndex >= 0 && audioSupported && (audioCodec = OpenCodec(format->streams[audioIndex])))
		{
			AVChannelLayout stereo = {};
			av_channel_layout_default(&stereo, 2);
			if (audioCodec->sample_rate <= 0 ||
				swr_alloc_set_opts2(&swr, &stereo, AV_SAMPLE_FMT_S16, audioCodec->sample_rate,
					&audioCodec->ch_layout, audioCodec->sample_fmt, audioCodec->sample_rate, 0, nullptr) < 0 ||
				swr_init(swr) < 0)
				avcodec_free_context(&audioCodec);
			else
			{
				alGenSources(1, &alSource);
				freeBuffers.resize(AUDIO_BUFFERS);
				alGenBuffers(AUDIO_BUFFERS, freeBuffers.data());
			}
		}
		if (!audioCodec)
		{
			if (audioIndex >= 0)
				format->streams[audioIndex]->discard = AVDISCARD_ALL;
			audioIndex = -1;
		}

		frame = av_frame_alloc();
		heldFrame = av_frame_alloc();
		if (!frame || !heldFrame)
			return "videoplayererroropen";

		audioEnd = !audioCodec;
		seekPending = true;
		clockStart = Clock::now();
		thread = std::thread(&VideoDecoder::Run, this);
		return "";
	}

	void VideoDecoder::SetPlaying(bool value)
	{
		{
			std::lock_guard<std::mutex> lock(mutex);
			if (playing == value)
				return;
			playing = value;
			if (playing && clockTime >= duration - pictureDuration * 0.5) // Play again from the start
			{
				seekRequested = true;
				seekTarget = 0.0;
			}
			if (!playing)
			{
				SetClockLocked(ClockLocked());
				running = false;
			}
		}
		wake.notify_all();
	}

	void VideoDecoder::SetActive(bool value)
	{
		{
			std::lock_guard<std::mutex> lock(mutex);
			if (active == value)
				return;
			active = value;
			if (!active)
			{
				SetClockLocked(ClockLocked());
				running = false;
			}
		}
		wake.notify_all();
	}

	void VideoDecoder::SetLoop(bool value)
	{
		std::lock_guard<std::mutex> lock(mutex);
		loop = value;
	}

	void VideoDecoder::SetVolume(float value)
	{
		std::lock_guard<std::mutex> lock(mutex);
		volume = std::min(1.0f, std::max(0.0f, value));
	}

	void VideoDecoder::SetTargetSize(int width, int height)
	{
		{
			std::lock_guard<std::mutex> lock(mutex);
			if (width == targetWidth && height == targetHeight)
				return;
			targetWidth = width;
			targetHeight = height;
			if (!playing && !seekRequested) // Redo the still picture in the new size
			{
				seekRequested = true;
				seekTarget = clockTime;
			}
		}
		wake.notify_all();
	}

	void VideoDecoder::Seek(double seconds)
	{
		{
			std::lock_guard<std::mutex> lock(mutex);
			seekRequested = true;
			seekTarget = std::min(duration, std::max(0.0, seconds));
			running = false;
			SetClockLocked(seekTarget);
		}
		wake.notify_all();
	}

	bool VideoDecoder::TakePicture(Picture& out)
	{
		std::lock_guard<std::mutex> lock(mutex);
		if (pictures.empty() || seekRequested)
			return false;

		int newest = -1;
		if (!firstShown)
			newest = 0;
		if (running)
		{
			double now = ClockLocked();
			while (newest + 1 < (int)pictures.size() && pictures[newest + 1].pts <= now + 0.002)
				newest++;
		}
		if (newest < 0)
			return false;

		firstShown = true;
		out = std::move(pictures[newest]);
		pictures.erase(pictures.begin(), pictures.begin() + newest + 1);
		wake.notify_all();
		return true;
	}

	bool VideoDecoder::GetPlaying()
	{
		std::lock_guard<std::mutex> lock(mutex);
		return playing;
	}

	double VideoDecoder::GetPosition()
	{
		std::lock_guard<std::mutex> lock(mutex);
		return std::min(duration, std::max(0.0, ClockLocked()));
	}

	long VideoDecoder::GetConvertedCount()
	{
		std::lock_guard<std::mutex> lock(mutex);
		return converted;
	}

	double VideoDecoder::ClockLocked() const
	{
		if (!running)
			return clockTime;
		return clockTime + std::chrono::duration<double>(Clock::now() - clockStart).count();
	}

	void VideoDecoder::SetClockLocked(double seconds)
	{
		clockTime = seconds;
		clockStart = Clock::now();
	}

	void VideoDecoder::Run()
	{
		while (true)
		{
			bool shouldPlay, seek = false, restart = false;
			double target = 0.0;
			size_t pictureCount;
			{
				std::lock_guard<std::mutex> lock(mutex);
				if (quit)
					break;

				if (active && seekRequested)
				{
					seek = true;
					target = seekTarget;
					seekRequested = running = firstShown = false;
					pictures.clear();
					SetClockLocked(target);
				}
				shouldPlay = playing && active && !seek;

				// Discard pictures that are already late, the main thread may be busy
				if (running)
					while (pictures.size() > 1 && pictures[1].pts <= ClockLocked())
						pictures.pop_front();
				pictureCount = pictures.size();
			}

			if (seek)
			{
				DoSeek(target, 0.0);
				continue;
			}

			if (alSource)
				UpdateAudio(shouldPlay);

			// Decode ahead a little
			bool worked = false, isActive;
			double queued = (double)audioSamples.size() / 2.0;
			if (audioCodec)
			{
				queued /= audioCodec->sample_rate;
				for (const AudioBuffer& buffer : audioQueue)
					queued += buffer.duration;
			}
			{
				std::lock_guard<std::mutex> lock(mutex);
				isActive = active;
			}
			if (isActive)
			{
				if (!videoEnd && pictureCount < VIDEO_PICTURE_QUEUE)
					worked |= DecodeVideo();
				if (!audioEnd && queued < AUDIO_QUEUE_SECONDS)
					worked |= DecodeAudio();
			}

			{
				std::unique_lock<std::mutex> lock(mutex);

				// Start the clock when the first picture and sound are ready
				if (playing && active && !running && !seekRequested && !seekPending &&
					(firstShown || !pictures.empty() || videoEnd) && (audioEnd || queued >= AUDIO_START_SECONDS))
				{
					running = true;
					clockStart = Clock::now();
				}

				// Reached the end
				if (running && videoEnd && audioEnd && ClockLocked() >= std::max(videoEndTime, audioEndTime) - 0.001)
				{
					if (loop)
						restart = true;
					else
					{
						playing = running = false;
						SetClockLocked(duration);
					}
				}

				if (restart)
				{
					seekRequested = true;
					seekTarget = 0.0;
				}
				else if (!worked && !quit && !(active && seekRequested))
				{
					if (running || (playing && active))
						wake.wait_for(lock, std::chrono::milliseconds(5));
					else if (alSource && !audioQueue.empty())
						wake.wait_for(lock, std::chrono::milliseconds(50)); // Notices a change that came just before
					else
						wake.wait_for(lock, std::chrono::milliseconds(200));
				}
			}
		}
	}

	bool VideoDecoder::Demux()
	{
		if (demuxEnd)
			return false;

		AVPacket* packet = av_packet_alloc();
		if (!packet || av_read_frame(format, packet) < 0)
		{
			av_packet_free(&packet);
			demuxEnd = true;
			return false;
		}

		if (packet->stream_index == videoIndex)
			videoPackets.push_back(packet);
		else if (packet->stream_index == audioIndex)
			audioPackets.push_back(packet);
		else
			av_packet_free(&packet);
		return true;
	}

	static double FrameSeconds(const AVFrame* frame, AVRational timeBase, double startTime, double fallback)
	{
		if (frame->best_effort_timestamp == AV_NOPTS_VALUE)
			return fallback;
		return frame->best_effort_timestamp * av_q2d(timeBase) - startTime;
	}

	bool VideoDecoder::DecodeVideo()
	{
		int res = avcodec_receive_frame(videoCodec, frame);
		if (res == 0)
		{
			HandlePicture(frame, FrameSeconds(frame, format->streams[videoIndex]->time_base, startTime, videoEndTime));
			av_frame_unref(frame);
			return true;
		}

		if (res != AVERROR(EAGAIN))
		{
			videoEnd = true;

			// Seeked past the last picture, show that one
			if (seekPending && heldFrame->width)
				Convert(heldFrame, heldPts);
			seekPending = false;
			av_frame_unref(heldFrame);
			return true;
		}

		while (videoPackets.empty() && Demux());
		if (videoPackets.empty())
			avcodec_send_packet(videoCodec, nullptr);
		else
		{
			AVPacket* packet = videoPackets.front();
			videoPackets.pop_front();
			avcodec_send_packet(videoCodec, packet); // Damaged packets are skipped
			av_packet_free(&packet);
		}
		return true;
	}

	void VideoDecoder::HandlePicture(AVFrame* picture, double pts)
	{
		videoEndTime = pts + pictureDuration;

		if (seekPending)
		{
			// Landed after the target, try from further back
			if (pts > skipUntil + 0.001 && !heldFrame->width && seekBack < skipUntil)
			{
				DoSeek(skipUntil, std::max(1.0, seekBack * 2.0));
				return;
			}

			// Skip to the picture that is visible at the target
			if (pts + pictureDuration <= skipUntil + 0.001)
			{
				av_frame_unref(heldFrame);
				av_frame_move_ref(heldFrame, picture);
				heldPts = pts;
				return;
			}
			seekPending = false;
			av_frame_unref(heldFrame);
		}

		Convert(picture, pts);
	}

	void VideoDecoder::Convert(AVFrame* picture, double pts)
	{
		// Limit to the shown size
		int maxWidth, maxHeight;
		{
			std::lock_guard<std::mutex> lock(mutex);
			if (seekRequested || quit)
				return;
			if (running && !pictures.empty() && pts + pictureDuration < ClockLocked() - 0.1) // Too late to show
				return;
			maxWidth = targetWidth;
			maxHeight = targetHeight;
		}
		double scale = 1.0;
		if (maxWidth > 0 && maxHeight > 0)
			scale = std::min(1.0, std::min(maxWidth / (double)displayWidth, maxHeight / (double)displayHeight));

		Picture out;
		out.pts = pts;
		out.width = std::max(2, (int)std::lround(displayWidth * scale));
		out.height = std::max(2, (int)std::lround(displayHeight * scale));
		int width = (rotation % 2) ? out.height : out.width;
		int height = (rotation % 2) ? out.width : out.height;

		sws = sws_getCachedContext(sws, picture->width, picture->height, (AVPixelFormat)picture->format,
			width, height, AV_PIX_FMT_RGBA, SWS_BILINEAR, nullptr, nullptr, nullptr);
		if (!sws)
			return;

		int space = picture->colorspace;
		if (space == AVCOL_SPC_UNSPECIFIED)
			space = (picture->height >= 720) ? AVCOL_SPC_BT709 : AVCOL_SPC_SMPTE170M;
		sws_setColorspaceDetails(sws, sws_getCoefficients(space), picture->color_range == AVCOL_RANGE_JPEG,
			sws_getCoefficients(SWS_CS_DEFAULT), 1, 0, 1 << 16, 1 << 16);

		std::vector<uint8_t> pixels((size_t)width * height * 4 + 64);
		uint8_t* data[4] = { pixels.data(), nullptr, nullptr, nullptr };
		int lines[4] = { width * 4, 0, 0, 0 };
		sws_scale(sws, picture->data, picture->linesize, 0, picture->height, data, lines);

		if (rotation == 0)
			out.rgba = std::move(pixels);
		else
		{
			out.rgba.resize(pixels.size());
			const uint32_t* src = (const uint32_t*)pixels.data();
			uint32_t* dst = (uint32_t*)out.rgba.data();
			for (int y = 0; y < height; y++)
			{
				for (int x = 0; x < width; x++)
				{
					int dx, dy;
					if (rotation == 1) { dx = height - 1 - y; dy = x; }
					else if (rotation == 2) { dx = width - 1 - x; dy = height - 1 - y; }
					else { dx = y; dy = width - 1 - x; }
					dst[(size_t)dy * out.width + dx] = src[(size_t)y * width + x];
				}
			}
		}

		std::lock_guard<std::mutex> lock(mutex);
		if (!seekRequested)
			pictures.push_back(std::move(out));
		converted++;
	}

	bool VideoDecoder::DecodeAudio()
	{
		int res = avcodec_receive_frame(audioCodec, frame);
		if (res == 0)
		{
			double rate = audioCodec->sample_rate;
			double pts = FrameSeconds(frame, format->streams[audioIndex]->time_base, startTime, audioEndTime);
			std::vector<int16_t> samples((size_t)swr_get_out_samples(swr, frame->nb_samples) * 2);
			uint8_t* data = (uint8_t*)samples.data();
			int count = swr_convert(swr, &data, (int)samples.size() / 2, (const uint8_t**)frame->extended_data, frame->nb_samples);
			av_frame_unref(frame);
			if (count <= 0)
				return true;

			// Skip sound before the seek target
			int skip = std::min(count, std::max(0, (int)std::lround((skipUntil - pts) * rate)));
			audioEndTime = pts + count / rate;
			if (skip == count)
				return true;

			if (audioSamples.empty())
				audioSamplesPts = pts + skip / rate;
			audioSamples.insert(audioSamples.end(), samples.begin() + skip * 2, samples.begin() + count * 2);
			if (audioSamples.size() >= AUDIO_BUFFER_SAMPLES * 2)
				QueueAudio();
			return true;
		}

		if (res != AVERROR(EAGAIN))
		{
			QueueAudio();
			audioEnd = true;
			return true;
		}

		while (audioPackets.empty() && Demux());
		if (audioPackets.empty())
			avcodec_send_packet(audioCodec, nullptr);
		else
		{
			AVPacket* packet = audioPackets.front();
			audioPackets.pop_front();
			avcodec_send_packet(audioCodec, packet);
			av_packet_free(&packet);
		}
		return true;
	}

	void VideoDecoder::QueueAudio()
	{
		if (audioSamples.empty() || freeBuffers.empty())
			return;

		AudioBuffer buffer;
		buffer.id = freeBuffers.back();
		buffer.pts = audioSamplesPts;
		buffer.duration = (audioSamples.size() / 2) / (double)audioCodec->sample_rate;
		freeBuffers.pop_back();
		alBufferData(buffer.id, AL_FORMAT_STEREO16, audioSamples.data(), (ALsizei)(audioSamples.size() * sizeof(int16_t)), audioCodec->sample_rate);
		alSourceQueueBuffers(alSource, 1, &buffer.id);
		audioQueue.push_back(buffer);
		audioSamples.clear();
	}

	void VideoDecoder::UpdateAudio(bool shouldPlay)
	{
		float gain;
		bool clockRunning;
		{
			std::lock_guard<std::mutex> lock(mutex);
			gain = volume;
			clockRunning = running;
		}
		if (gain != appliedVolume)
		{
			alSourcef(alSource, AL_GAIN, gain);
			appliedVolume = gain;
		}

		ALint state, processed = 0;
		alGetSourcei(alSource, AL_SOURCE_STATE, &state);
		if (!shouldPlay || !clockRunning)
		{
			if (state == AL_PLAYING)
				alSourcePause(alSource);
			return;
		}

		// Reuse buffers that have been heard
		alGetSourcei(alSource, AL_BUFFERS_PROCESSED, &processed);
		while (processed-- > 0 && !audioQueue.empty())
		{
			ALuint id;
			alSourceUnqueueBuffers(alSource, 1, &id);
			freeBuffers.push_back(id);
			audioQueue.pop_front();
		}

		if (audioQueue.empty())
			return;

		if (state != AL_PLAYING)
		{
			// The sound may begin later than the video
			{
				std::lock_guard<std::mutex> lock(mutex);
				if (audioQueue.front().pts > ClockLocked() + 0.02)
					return;
			}
			alSourcePlay(alSource);
			return;
		}

		// The sound is the master clock, ignore the small steps of the mixer
		ALfloat offset = 0.0f;
		alGetSourcef(alSource, AL_SEC_OFFSET, &offset);
		double heard = audioQueue.front().pts + offset;
		std::lock_guard<std::mutex> lock(mutex);
		if (running && !seekRequested && std::fabs(heard - ClockLocked()) > 0.04)
			SetClockLocked(heard);
	}

	void VideoDecoder::ClearAudio()
	{
		alSourceStop(alSource);
		alSourcei(alSource, AL_BUFFER, 0); // Unqueues everything
		for (const AudioBuffer& buffer : audioQueue)
			freeBuffers.push_back(buffer.id);
		audioQueue.clear();
		audioSamples.clear();
	}

	void VideoDecoder::ClearPackets()
	{
		for (AVPacket* packet : videoPackets)
			av_packet_free(&packet);
		for (AVPacket* packet : audioPackets)
			av_packet_free(&packet);
		videoPackets.clear();
		audioPackets.clear();
	}

	void VideoDecoder::DoSeek(double seconds, double back)
	{
		AVStream* stream = format->streams[videoIndex];
		int64_t timestamp = (int64_t)std::floor((std::max(0.0, seconds - back) + startTime) / av_q2d(stream->time_base));
		if (av_seek_frame(format, videoIndex, timestamp, AVSEEK_FLAG_BACKWARD) < 0)
			av_seek_frame(format, videoIndex, timestamp, 0);

		ClearPackets();
		avcodec_flush_buffers(videoCodec);
		av_frame_unref(heldFrame);
		if (audioCodec)
		{
			avcodec_flush_buffers(audioCodec);
			swr_init(swr);
			ClearAudio();
		}

		demuxEnd = videoEnd = false;
		audioEnd = !audioCodec;
		seekPending = true;
		skipUntil = seconds;
		seekBack = back;
		videoEndTime = audioEndTime = seconds;
	}
}
