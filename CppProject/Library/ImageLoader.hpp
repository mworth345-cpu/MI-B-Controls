#pragma once

// v43 Image Previewer: loads one image on its own thread and plays animated GIFs.
// Kept free of GML types so it can be tested outside the application.

#include <condition_variable>
#include <memory>
#include <mutex>
#include <thread>
#include <vector>

#include <QImage>
#include <QSize>
#include <QString>

namespace CppProject
{
	struct ImageLoader
	{
		struct Frame
		{
			QImage image; // RGBA8888, may be smaller than the original for the graphics card
			QSize size; // Original size
			bool hasAlpha = false;
			bool first = false; // First frame of a newly opened file
			bool animated = false;
		};

		~ImageLoader();

		// Starts loading a file and forgets the previous one, never waits for decoding.
		void Open(const QString& filename);
		void Close();

		// Animations only advance while active.
		void SetActive(bool value);

		// Moves the newest frame to "out", returns false if nothing changed.
		bool TakeFrame(Frame& out);

		// Text key of the error, empty when loading or loaded.
		QString GetError();

		// Total amount of decoded frames, used by tests to prove that decoding stops
		int GetDecodedCount();

	private:
		struct State
		{
			std::mutex mutex;
			std::condition_variable wake;
			bool quit = false, active = true, hasFrame = false, finished = false;
			Frame frame;
			QString error;
			int decoded = 0;
		};
		struct Job
		{
			std::shared_ptr<State> state;
			std::thread thread;
		};

		static void Run(std::shared_ptr<State> state, QString filename);
		static QString Load(State& state, const QString& filename);
		static bool Publish(State& state, QImage image, QSize size, bool first, bool animated);

		void CleanJobs(bool wait);

		std::shared_ptr<State> current;
		std::vector<Job> jobs; // Current and closed files that are still stopping
	};
}
