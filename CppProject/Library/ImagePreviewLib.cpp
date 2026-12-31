#include "Generated/Scripts.hpp"

#include "AppHandler.hpp"
#include "ImageLoader.hpp"
#include "Render/GraphicsApiHandler.hpp"
#include "Render/PrimitiveRenderer.hpp"
#include "Render/Texture.hpp"

#include <QDir>
#include <QFileInfo>

#include <algorithm>
#include <cmath>

#define IMAGE_CHECKER_SIZE	8

namespace CppProject
{
	// The Image Previewer docker shows one image at a time (v43)
	static ImageLoader* imagePreview = nullptr;
	static Texture* imagePreviewTexture = nullptr;
	static Texture* imagePreviewChecker = nullptr;
	static QSize imagePreviewSize;
	static BoolType imagePreviewAlpha = false, imagePreviewAnimated = false;

	static void FreeImagePreviewTexture()
	{
		if (!imagePreviewTexture)
			return;
		GFX->SubmitBatch(); // May still be used by queued vertices
		deleteAndReset(imagePreviewTexture);
		imagePreviewAnimated = false;
	}

	void image_preview_open(StringType filename)
	{
		if (!imagePreview)
			imagePreview = new ImageLoader;
		imagePreview->Open(filename); // The previous image is shown until this one is ready
	}

	void image_preview_close()
	{
		if (imagePreview)
			imagePreview->Close();
		FreeImagePreviewTexture();
	}

	void image_preview_free()
	{
		image_preview_close();
		deleteAndReset(imagePreview);
		if (imagePreviewChecker)
			GFX->SubmitBatch();
		deleteAndReset(imagePreviewChecker);
	}

	IntType image_preview_poll()
	{
		if (!imagePreview)
			return 0;

		ImageLoader::Frame frame;
		if (imagePreview->TakeFrame(frame))
		{
			FreeImagePreviewTexture();
			imagePreviewTexture = new Texture(frame.image);
			imagePreviewSize = frame.size;
			imagePreviewAlpha = frame.hasAlpha;
			imagePreviewAnimated = frame.animated;
			if (frame.first)
				return 2;
		}
		else if (imagePreviewTexture && !imagePreview->GetError().isEmpty())
			FreeImagePreviewTexture();

		return imagePreviewTexture ? 1 : 0;
	}

	StringType image_preview_get_error()
	{
		return imagePreview ? imagePreview->GetError() : "";
	}

	IntType image_preview_get_width()
	{
		return imagePreviewSize.width();
	}

	IntType image_preview_get_height()
	{
		return imagePreviewSize.height();
	}

	BoolType image_preview_is_animated()
	{
		return imagePreviewAnimated;
	}

	void image_preview_set_active(BoolType active)
	{
		if (imagePreview)
			imagePreview->SetActive(active);
	}

	// Same order as the file explorer, "2.png" before "10.png" (QCollator depends on the system for this)
	static int CompareNatural(const QString& a, const QString& b)
	{
		auto isDigit = [](QChar c) { return c >= '0' && c <= '9'; };
		int i = 0, j = 0;
		while (i < a.size() && j < b.size())
		{
			if (isDigit(a[i]) && isDigit(b[j]))
			{
				// Compare whole numbers without leading zeros, the longest is the largest
				while (i < a.size() && a[i] == '0')
					i++;
				while (j < b.size() && b[j] == '0')
					j++;
				int startI = i, startJ = j;
				while (i < a.size() && isDigit(a[i]))
					i++;
				while (j < b.size() && isDigit(b[j]))
					j++;
				if (i - startI != j - startJ)
					return (i - startI) - (j - startJ);
				int order = a.mid(startI, i - startI).compare(b.mid(startJ, j - startJ));
				if (order)
					return order;
			}
			else
			{
				QChar charA = a[i++].toLower(), charB = b[j++].toLower();
				if (charA != charB)
					return (int)charA.unicode() - (int)charB.unicode();
			}
		}
		return (a.size() - i) - (b.size() - j);
	}

	StringType image_preview_find_file(StringType filename, IntType direction)
	{
		QFileInfo info(filename.QStr());
		QStringList files = info.dir().entryList({ "*.png", "*.jpg", "*.jpeg", "*.webp", "*.bmp", "*.gif" }, QDir::Files | QDir::Readable);
		if (files.isEmpty())
			return "";

		std::sort(files.begin(), files.end(), [](const QString& a, const QString& b)
			{
				int order = CompareNatural(a, b);
				return order ? (order < 0) : (a < b);
			});

		int index = files.indexOf(info.fileName());
		if (index < 0) // The current file is gone
			index = (direction > 0) ? -1 : 0;
		index = (index + (int)direction + files.size()) % files.size();
		return info.dir().filePath(files[index]);
	}

	// Draws the part of a rectangle that is inside an area, without a clipping shader.
	static void DrawImagePart(Texture* texture, QRectF rect, QRectF area, RealType uSize, RealType vSize)
	{
		QRectF part = rect.intersected(area);
		if (part.isEmpty())
			return;

		RealType u1 = (part.left() - rect.left()) / rect.width() * uSize;
		RealType v1 = (part.top() - rect.top()) / rect.height() * vSize;
		RealType u2 = (part.right() - rect.left()) / rect.width() * uSize;
		RealType v2 = (part.bottom() - rect.top()) / rect.height() * vSize;
		PR->Begin(pr_trianglestrip, texture->GetId());
		draw_vertex_texture_color(part.left(), part.top(), u1, v1, -1, 1.0);
		draw_vertex_texture_color(part.right(), part.top(), u2, v1, -1, 1.0);
		draw_vertex_texture_color(part.left(), part.bottom(), u1, v2, -1, 1.0);
		draw_vertex_texture_color(part.right(), part.bottom(), u2, v2, -1, 1.0);
		draw_primitive_end();
		GFX->SubmitBatch();
	}

	void image_preview_draw(RealType x, RealType y, RealType width, RealType height, RealType zoom, RealType panX, RealType panY)
	{
		if (!imagePreviewTexture || width < 1.0 || height < 1.0)
			return;

		QRectF area(x, y, width, height);
		QRectF rect(
			std::round(x + width / 2.0 - panX * zoom), std::round(y + height / 2.0 - panY * zoom),
			std::max(1.0, std::round(imagePreviewSize.width() * zoom)), std::max(1.0, std::round(imagePreviewSize.height() * zoom))
		);

		BoolType filter = gpu_get_tex_filter();
		IntType mip = gpu_get_tex_mip_enable();
		BoolType repeat = GFX->texRepeat;

		// Checkerboard behind transparent images
		if (imagePreviewAlpha)
		{
			if (!imagePreviewChecker)
			{
				QImage img(2, 2, QImage::Format_RGBA8888);
				img.fill(QColor(102, 102, 102));
				img.setPixelColor(1, 0, QColor(153, 153, 153));
				img.setPixelColor(0, 1, QColor(153, 153, 153));
				imagePreviewChecker = new Texture(img);
			}
			gpu_set_tex_mip_enable(mip_off);
			gpu_set_texfilter(false);
			gpu_set_texrepeat(true);
			DrawImagePart(imagePreviewChecker, rect, area, rect.width() / (IMAGE_CHECKER_SIZE * 2), rect.height() / (IMAGE_CHECKER_SIZE * 2));
		}

		// Smooth when smaller than the original, exact pixels otherwise
		gpu_set_tex_mip_enable(zoom < 1.0 ? mip_on : mip_off);
		gpu_set_texfilter(zoom < 1.0);
		gpu_set_texrepeat(false);
		DrawImagePart(imagePreviewTexture, rect, area, 1.0, 1.0);

		gpu_set_tex_mip_enable(mip);
		gpu_set_texfilter(filter);
		gpu_set_texrepeat(repeat);
	}
}
