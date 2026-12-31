#pragma once

// v43 Video Player: MP4 (H.264 + AAC) decoder running on its own thread.
// Kept free of Qt/GML types so it can be tested outside the application.

#include <chrono>
#include <condition_variable>
#include <cstdint>
#include <deque>
#include <mutex>
#include <string>
#include <thread>
#include <vector>

#include <AL/al.h>

struct AVCodecContext;
struct AVFormatContext;
struct AVFrame;
struct AVPacket;
struct SwrContext;
struct SwsContext;

namespace CppProject
{
	struct VideoDecoder
	{
		// A decoded picture, already scaled to the size it is shown at
		struct Picture
		{
			double pts = 0.0;
			int width = 0, height = 0;
			std::vector<uint8_t> rgba;
		};

		VideoDecoder() = default;
		~VideoDecoder();
		VideoDecoder(const VideoDecoder&) = delete;
		VideoDecoder& operator=(const VideoDecoder&) = delete;

		// Opens a file and starts the decoding thread, paused on the first picture.
		// Returns an empty string, or the text key of the error.
		std::string Open(const std::string& filename, bool audioSupported);

		// Controls, called from the main thread. None of them wait for decoding.
		void SetPlaying(bool value);
		void SetActive(bool value); // false stops all decoding and sound
		void SetLoop(bool value);
		void SetVolume(float value);
		void SetTargetSize(int width, int height);
		void Seek(double seconds);

		// Moves the newest due picture to "out", returns false if nothing changed.
		bool TakePicture(Picture& out);

		bool GetPlaying();
		double GetPosition();
		double GetDuration() const { return duration; }
		bool HasAudio() const { return audioCodec != nullptr; }
		int GetWidth() const { return displayWidth; }
		int GetHeight() const { return displayHeight; }

		// Total amount of pictures converted, used by tests to prove that decoding stops
		long GetConvertedCount();

	private:
		typedef std::chrono::steady_clock Clock;
		struct AudioBuffer { ALuint id; double pts, duration; };

		void Run();
		bool Demux();
		bool DecodeVideo();
		bool DecodeAudio();
		void HandlePicture(AVFrame* frame, double pts);
		void Convert(AVFrame* frame, double pts);
		void QueueAudio();
		void UpdateAudio(bool shouldPlay);
		void ClearAudio();
		void ClearPackets();
		void DoSeek(double seconds, double back);
		double ClockLocked() const;
		void SetClockLocked(double seconds);

		// Shared, protected by the mutex
		std::mutex mutex;
		std::condition_variable wake;
		std::deque<Picture> pictures;
		bool quit = false, playing = false, active = true, loop = false;
		bool running = false; // Clock is advancing
		bool firstShown = false; // First picture after a seek has been taken
		bool seekRequested = false;
		double seekTarget = 0.0;
		double clockTime = 0.0;
		Clock::time_point clockStart;
		float volume = 1.0f;
		int targetWidth = 0, targetHeight = 0;
		long converted = 0;

		// Constant while the thread runs
		double duration = 0.0, startTime = 0.0, pictureDuration = 1.0 / 30.0;
		int displayWidth = 0, displayHeight = 0, rotation = 0;
		int videoIndex = -1, audioIndex = -1;

		// Used by the thread only
		std::thread thread;
		AVFormatContext* format = nullptr;
		AVCodecContext* videoCodec = nullptr;
		AVCodecContext* audioCodec = nullptr;
		SwsContext* sws = nullptr;
		SwrContext* swr = nullptr;
		AVFrame* frame = nullptr;
		AVFrame* heldFrame = nullptr; // Last picture skipped by a seek
		double heldPts = 0.0;
		std::deque<AVPacket*> videoPackets, audioPackets;
		bool demuxEnd = false, videoEnd = false, audioEnd = false;
		bool seekPending = false; // No picture found yet for the last seek
		double skipUntil = 0.0, seekBack = 0.0, videoEndTime = 0.0, audioEndTime = 0.0;
		ALuint alSource = 0;
		std::vector<ALuint> freeBuffers;
		std::deque<AudioBuffer> audioQueue;
		std::vector<int16_t> audioSamples; // Interleaved stereo not yet queued
		double audioSamplesPts = 0.0;
		float appliedVolume = -1.0f;
	};
}
