// MCP build (Linux system-Qt only): prebuilt libzip.a was compiled against
// Qt's bundled zlib and references z_-prefixed symbols. Forward them to
// system zlib. Empty translation unit in every other configuration.
#if defined(MI_SYSTEM_QT) && defined(__linux__)
#include <zlib.h>

extern "C" {
int z_inflate(z_streamp strm, int flush) { return inflate(strm, flush); }
int z_inflateEnd(z_streamp strm) { return inflateEnd(strm); }
int z_inflateInit2_(z_streamp strm, int windowBits, const char* version,
                    int stream_size)
{
    return inflateInit2_(strm, windowBits, version, stream_size);
}
int z_deflate(z_streamp strm, int flush) { return deflate(strm, flush); }
int z_deflateEnd(z_streamp strm) { return deflateEnd(strm); }
int z_deflateInit2_(z_streamp strm, int level, int method, int windowBits,
                    int memLevel, int strategy, const char* version,
                    int stream_size)
{
    return deflateInit2_(strm, level, method, windowBits, memLevel, strategy,
                         version, stream_size);
}
uLong z_crc32(uLong crc, const Bytef* buf, uInt len)
{
    return crc32(crc, buf, len);
}
const char* z_zError(int err) { return zError(err); }
}
#endif
