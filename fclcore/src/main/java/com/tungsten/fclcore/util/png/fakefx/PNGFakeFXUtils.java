package com.tungsten.fclcore.util.png.fakefx;

import com.tungsten.fclcore.util.png.PNGType;
import com.tungsten.fclcore.util.png.PNGWriter;
import com.tungsten.fclcore.util.png.image.ArgbImageWrapper;

import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.OutputStream;
import java.io.UncheckedIOException;
import java.nio.file.Files;
import java.nio.file.Path;

/**
 * Android 版基于 Bitmap；这里换成 {@link BufferedImage}（JVM 原生），
 * 写出仍是同一套 PNGWriter，字节输出与类型参数不变。
 */
public final class PNGFakeFXUtils {
    private PNGFakeFXUtils() {
    }

    public static ArgbImageWrapper<BufferedImage> asArgbImage(BufferedImage image) {
        return new ArgbImageWrapper<BufferedImage>(image, image.getWidth(), image.getHeight()) {
            @Override
            public int getArgb(int x, int y) {
                return image.getRGB(x, y);
            }
        };
    }

    public static void writeImage(BufferedImage image, Path file) throws IOException {
        writeImage(image, Files.newOutputStream(file));
    }

    public static void writeImage(BufferedImage image, Path file, PNGType type) throws IOException {
        writeImage(image, Files.newOutputStream(file), type);
    }

    public static void writeImage(BufferedImage image, Path file, PNGType type, int compressLevel) throws IOException {
        writeImage(image, Files.newOutputStream(file), type, compressLevel);
    }

    public static byte[] writeImageToArray(BufferedImage image) {
        return writeImageToArray(image, PNGType.RGBA, PNGWriter.DEFAULT_COMPRESS_LEVEL);
    }

    public static byte[] writeImageToArray(BufferedImage image, PNGType type) {
        return writeImageToArray(image, type, PNGWriter.DEFAULT_COMPRESS_LEVEL);
    }

    public static byte[] writeImageToArray(BufferedImage image, PNGType type, int compressLevel) {
        int estimatedSize = (int) (
                (long) image.getWidth() * image.getHeight()
                        * (type == PNGType.RGB ? 3 : 4)
                        + 32);

        if (compressLevel != 1) {
            estimatedSize /= 2;
        }

        try {
            ByteArrayOutputStream temp = new ByteArrayOutputStream(Integer.max(estimatedSize, 32));
            writeImage(image, temp, type, compressLevel);
            return temp.toByteArray();
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }

    private static void writeImage(BufferedImage image, OutputStream out) throws IOException {
        writeImage(image, out, PNGType.RGBA, PNGWriter.DEFAULT_COMPRESS_LEVEL);
    }

    private static void writeImage(BufferedImage image, OutputStream out, PNGType type) throws IOException {
        writeImage(image, out, type, PNGWriter.DEFAULT_COMPRESS_LEVEL);
    }

    private static void writeImage(BufferedImage image, OutputStream out, PNGType type, int compressLevel) throws IOException {
        new PNGWriter(out, type, compressLevel).write(asArgbImage(image));
    }
}
