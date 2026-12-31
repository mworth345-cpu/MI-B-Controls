#include "ImageLoader.hpp"

#include <algorithm>
#include <chrono>
#include <cstring>

#include <QBuffer>
#include <QByteArray>
#include <QFile>
#include <QImageReader>
#include <QtEndian>

extern "C"
{
	#include <libavcodec/avcodec.h>
	#include <libswscale/swscale.h>
}

#define IMAGE_MAX_FILE_SIZE		(512ll * 1024 * 1024)
#define IMAGE_MAX_PIXELS		(128ll * 1024 * 1024) // 512 MB when decoded
#define IMAGE_MAX_TEXTURE_SIZE	16384

namespace CppProject
{
	ImageLoader::~ImageLoader()
	{
		Close();
		CleanJobs(true);
	}

	void ImageLoader::Open(const QString& filename)
	{
		Close();
		current = std::make_shared<State>();
		jobs.push_back({ current, std::thread(&ImageLoader::Run, current, filename) });
	}

	void ImageLoader::Close()
	{
		if (current)
		{
			{
				std::lock_guard<std::mutex> lock(current->mutex);
				current->quit = true;
			}
			current->wake.notify_all();
			current.reset();
		}
		CleanJobs(false);
	}

	void ImageLoader::CleanJobs(bool wait)
	{
		for (size_t i = 0; i < jobs.size();)
		{
			bool finished;
			{
				std::lock_guard<std::mutex> lock(jobs[i].state->mutex);
				finished = jobs[i].state->finished;
			}
			if (finished || wait)
			{
				jobs[i].thread.join();
				jobs.erase(jobs.begin() + i);
			}
			else
				i++;
		}
	}

	void ImageLoader::SetActive(bool value)
	{
		if (!current)
			return;
		{
			std::lock_guard<std::mutex> lock(current->mutex);
			if (current->active == value)
				return;
			current->active = value;
		}
		current->wake.notify_all();
	}

	bool ImageLoader::TakeFrame(Frame& out)
	{
		if (!current)
			return false;

		std::lock_guard<std::mutex> lock(current->mutex);
		if (!current->hasFrame)
			return false;

		out = std::move(current->frame);
		current->frame = {};
		current->hasFrame = false;
		return true;
	}

	QString ImageLoader::GetError()
	{
		if (!current)
			return "";
		std::lock_guard<std::mutex> lock(current->mutex);
		return current->error;
	}

	int ImageLoader::GetDecodedCount()
	{
		if (!current)
			return 0;
		std::lock_guard<std::mutex> lock(current->mutex);
		return current->decoded;
	}

	void ImageLoader::Run(std::shared_ptr<State> state, QString filename)
	{
		QString error;
		try
		{
			error = Load(*state, filename);
		}
		catch (const std::bad_alloc&)
		{
			error = "imagepreviewerrorsize";
		}

		std::lock_guard<std::mutex> lock(state->mutex);
		state->error = error;
		state->finished = true;
	}

	bool ImageLoader::Publish(State& state, QImage image, QSize size, bool first, bool animated)
	{
		Frame frame;
		frame.size = size;
		frame.hasAlpha = image.hasAlphaChannel();
		frame.first = first;
		frame.animated = animated;
		if (image.width() > IMAGE_MAX_TEXTURE_SIZE || image.height() > IMAGE_MAX_TEXTURE_SIZE)
			image = image.scaled(IMAGE_MAX_TEXTURE_SIZE, IMAGE_MAX_TEXTURE_SIZE, Qt::KeepAspectRatio, Qt::SmoothTransformation);
		frame.image = image.convertToFormat(QImage::Format_RGBA8888);
		if (frame.image.isNull())
			return false;

		std::lock_guard<std::mutex> lock(state.mutex);
		if (state.hasFrame && state.frame.first) // Not taken yet
			frame.first = true;
		state.frame = std::move(frame);
		state.hasFrame = true;
		state.decoded++;
		return true;
	}

	// Animated WebP: wrap the first frame as a still image, FFmpeg only decodes those.
	static QByteArray GetWebPStill(const QByteArray& data)
	{
		const uchar* bytes = (const uchar*)data.constData();
		if (data.size() < 30 || memcmp(bytes + 12, "VP8X", 4) != 0 || !(bytes[20] & 0x02))
			return data;

		qint64 pos = 12;
		while (pos + 8 <= data.size())
		{
			qint64 size = qFromLittleEndian<quint32>(bytes + pos + 4);
			if (memcmp(bytes + pos, "ANMF", 4) == 0 && size > 16 && pos + 8 + size <= data.size())
			{
				QByteArray header("VP8X\x0a\0\0\0", 8);
				header.append((char)(bytes[20] & 0x10)); // Alpha
				header.append(3, '\0');
				header.append((const char*)bytes + pos + 8 + 6, 6); // Frame width and height
				QByteArray body = header + data.mid(pos + 8 + 16, size - 16);
				uchar length[4];
				qToLittleEndian<quint32>(body.size() + 4, length);
				return QByteArray("RIFF") + QByteArray((const char*)length, 4) + "WEBP" + body;
			}
			pos += 8 + size + (size & 1);
		}
		return data;
	}

	static QImage DecodeWebP(const QByteArray& file, QString& error)
	{
		// Missing when the bundled FFmpeg was not rebuilt
		const AVCodec* codec = avcodec_find_decoder(AV_CODEC_ID_WEBP);
		if (!codec)
		{
			error = "imagepreviewerrorwebp";
			return QImage();
		}

		QByteArray data = GetWebPStill(file);
		QImage image;
		AVCodecContext* context = avcodec_alloc_context3(codec);
		AVPacket* packet = av_packet_alloc();
		AVFrame* frame = av_frame_alloc();
		if (context && packet && frame)
		{
			context->thread_count = 1;
			context->max_pixels = IMAGE_MAX_PIXELS;
			if (avcodec_open2(context, codec, nullptr) == 0 && av_new_packet(packet, data.size()) == 0)
			{
				memcpy(packet->data, data.constData(), data.size());
				if (avcodec_send_packet(context, packet) == 0 && avcodec_receive_frame(context, frame) == 0)
				{
					AVPixelFormat format = (AVPixelFormat)frame->format;
					bool alpha = (format == AV_PIX_FMT_YUVA420P || format == AV_PIX_FMT_ARGB);
					SwsContext* sws = sws_getContext(frame->width, frame->height, format, frame->width, frame->height, AV_PIX_FMT_RGBA,
						SWS_BILINEAR | SWS_ACCURATE_RND | SWS_FULL_CHR_H_INT, nullptr, nullptr, nullptr);
					image = QImage(frame->width, frame->height, alpha ? QImage::Format_RGBA8888 : QImage::Format_RGBX8888);
					if (sws && !image.isNull())
					{
						uint8_t* planes[4] = { image.bits(), nullptr, nullptr, nullptr };
						int lines[4] = { (int)image.bytesPerLine(), 0, 0, 0 };
						sws_scale(sws, frame->data, frame->linesize, 0, frame->height, planes, lines);
					}
					sws_freeContext(sws);
				}
			}
		}
		av_frame_free(&frame);
		av_packet_free(&packet);
		avcodec_free_context(&context);

		if (image.isNull())
			error = "imagepreviewerroropen";
		return image;
	}

	QString ImageLoader::Load(State& state, const QString& filename)
	{
		QFile file(filename);
		if (!file.open(QFile::ReadOnly))
			return "imagepreviewerroropen";
		if (file.size() > IMAGE_MAX_FILE_SIZE)
			return "imagepreviewerrorsize";
		QByteArray data = file.readAll();
		file.close();

		// WebP is not part of the bundled Qt
		if (data.size() > 16 && data.startsWith("RIFF") && data.mid(8, 4) == "WEBP")
		{
			QString error;
			QImage image = DecodeWebP(data, error);
			if (image.isNull())
				return error;
			return Publish(state, image, image.size(), true, false) ? "" : "imagepreviewerrorsize";
		}

		// The format is found from the content, only the supported ones are read
		QBuffer buffer(&data);
		buffer.open(QBuffer::ReadOnly);
		QByteArray format = QImageReader::imageFormat(&buffer);
		if (format != "png" && format != "jpeg" && format != "jpg" && format != "bmp" && format != "gif")
			return "imagepreviewerrorformat";

		typedef std::chrono::steady_clock Clock;
		Clock::time_point due = Clock::now();
		bool first = true;
		while (true) // Each pass plays the whole animation
		{
			buffer.seek(0);
			QImageReader reader(&buffer, format);
			reader.setAutoTransform(true); // Photo orientation
			QSize size = reader.size();
			if ((qint64)size.width() * size.height() > IMAGE_MAX_PIXELS)
				return "imagepreviewerrorsize";

			int frames = 0;
			QImage image, next;
			if (!reader.read(&image))
				return first ? "imagepreviewerroropen" : "";
			while (true)
			{
				// Browsers show frames without a proper delay for 100 ms
				int delay = reader.nextImageDelay();
				if (delay <= 10)
					delay = 100;
				bool more = (format == "gif" && reader.read(&next));
				bool animated = (format == "gif" && (more || frames > 0 || !first));

				// Wait until the frame is due, time does not pass while inactive
				{
					std::unique_lock<std::mutex> lock(state.mutex);
					while (!state.quit && !first && (!state.active || Clock::now() < due))
					{
						if (state.active)
							state.wake.wait_until(lock, due);
						else
						{
							state.wake.wait(lock);
							due = Clock::now();
						}
					}
					if (state.quit)
						return "";
				}

				if (!Publish(state, image, image.size(), first, animated))
					return "imagepreviewerrorsize";
				if (!animated)
					return "";

				due = std::max(due + std::chrono::milliseconds(delay), Clock::now());
				first = false;
				frames++;
				if (!more)
					break;
				image = next;
				next = QImage();
			}
			if (frames < 2)
				return "";
		}
	}
}
