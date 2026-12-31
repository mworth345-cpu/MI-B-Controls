#include "Generated/Scripts.hpp"

#include "AppHandler.hpp"
#include "AppWindow.hpp"
#include "Render/GraphicsApiHandler.hpp"
#include "Render/PrimitiveRenderer.hpp"
#include "Render/Texture.hpp"
#include "VideoDecoder.hpp"

#include <QWindow>

#define VIDEO_SIZE_STEP		64	// Avoids converting again for every pixel when resizing

namespace CppProject
{
	// The Video Player docker plays one video at a time (v43)
	static VideoDecoder* videoPlayer = nullptr;
	static Texture* videoPlayerTexture = nullptr;

	StringType video_player_open(StringType filename)
	{
		video_player_close();

		VideoDecoder* decoder = new VideoDecoder;
		std::string error = decoder->Open(filename.ToStdString(), App->audioSupported);
		if (!error.empty())
		{
			WARNING("Video player: Could not open file, " + QString::fromStdString(error));
			delete decoder;
			return QString::fromStdString(error);
		}

		videoPlayer = decoder;
		return "";
	}

	void video_player_close()
	{
		deleteAndReset(videoPlayer);
		if (videoPlayerTexture)
		{
			GFX->SubmitBatch(); // May still be used by queued vertices
			deleteAndReset(videoPlayerTexture);
		}
	}

	BoolType video_player_is_open()
	{
		return (videoPlayer != nullptr);
	}

	void video_player_set_playing(BoolType playing)
	{
		if (videoPlayer)
			videoPlayer->SetPlaying(playing);
	}

	BoolType video_player_get_playing()
	{
		return (videoPlayer && videoPlayer->GetPlaying());
	}

	void video_player_set_active(BoolType active)
	{
		if (videoPlayer)
			videoPlayer->SetActive(active);
	}

	void video_player_set_loop(BoolType loop)
	{
		if (videoPlayer)
			videoPlayer->SetLoop(loop);
	}

	void video_player_set_volume(RealType volume)
	{
		if (videoPlayer)
			videoPlayer->SetVolume(volume);
	}

	void video_player_seek(RealType seconds)
	{
		if (videoPlayer)
			videoPlayer->Seek(seconds);
	}

	RealType video_player_get_position()
	{
		return videoPlayer ? videoPlayer->GetPosition() : 0.0;
	}

	RealType video_player_get_duration()
	{
		return videoPlayer ? videoPlayer->GetDuration() : 0.0;
	}

	void video_player_draw(RealType x, RealType y, RealType width, RealType height)
	{
		if (!videoPlayer || width < 1.0 || height < 1.0)
			return;

		videoPlayer->SetTargetSize((int)std::ceil(width / VIDEO_SIZE_STEP) * VIDEO_SIZE_STEP, (int)std::ceil(height / VIDEO_SIZE_STEP) * VIDEO_SIZE_STEP);

		// Upload new picture
		VideoDecoder::Picture picture;
		if (videoPlayer->TakePicture(picture))
		{
			GFX->SubmitBatch();
			deleteAndReset(videoPlayerTexture);
			videoPlayerTexture = new Texture(QImage(picture.rgba.data(), picture.width, picture.height, picture.width * 4, QImage::Format_RGBA8888));
		}
		if (!videoPlayerTexture)
			return;

		// Fit inside the area
		RealType scale = std::min(width / videoPlayer->GetWidth(), height / videoPlayer->GetHeight());
		RealType w = std::max(1.0, std::round(videoPlayer->GetWidth() * scale));
		RealType h = std::max(1.0, std::round(videoPlayer->GetHeight() * scale));
		x = std::round(x + (width - w) / 2.0);
		y = std::round(y + (height - h) / 2.0);

		BoolType filter = gpu_get_tex_filter();
		gpu_set_texfilter(true);
		PR->Begin(pr_trianglestrip, videoPlayerTexture->GetId());
		draw_vertex_texture_color(x, y, 0, 0, -1, 1.0);
		draw_vertex_texture_color(x + w, y, 1, 0, -1, 1.0);
		draw_vertex_texture_color(x, y + h, 0, 1, -1, 1.0);
		draw_vertex_texture_color(x + w, y + h, 1, 1, -1, 1.0);
		draw_primitive_end();
		GFX->SubmitBatch();
		gpu_set_texfilter(filter);
	}

	void window_set_topmost(IntType window, BoolType topmost)
	{
		for (AppWindow* win : App->windows)
		{
			if (win->id != window || win->closing)
				continue;

		#ifdef OS_WINDOWS
			// Changing the Qt window flags would recreate the window and its swap chain
			SetWindowPos((HWND)win->winId(), topmost ? HWND_TOPMOST : HWND_NOTOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
		#else
			if (win->windowHandle())
				win->windowHandle()->setFlag(Qt::WindowStaysOnTopHint, topmost);
		#endif
			return;
		}
	}
}
