package vn.edu.vhu.ltdd.appadminproject;

import android.graphics.Bitmap;
import android.graphics.Color;

import androidx.annotation.NonNull;

import com.google.zxing.BarcodeFormat;
import com.google.zxing.EncodeHintType;
import com.google.zxing.MultiFormatWriter;
import com.google.zxing.common.BitMatrix;

import org.json.JSONObject;

import java.util.EnumMap;
import java.util.Locale;
import java.util.Map;

public final class QrCodeGenerator {

    private QrCodeGenerator() { }

    @NonNull
    public static String buildTicketPayload(
            @NonNull String plate,
            @NonNull String vehicleType,
            int lotId
    ) {
        String cleanPlate = plate.trim().toUpperCase(Locale.ROOT);
        String cleanType = vehicleType.trim().toUpperCase(Locale.ROOT);
        try {
            JSONObject obj = new JSONObject();
            obj.put("app", "bai-giu-xe");
            obj.put("bien_so", cleanPlate);
            obj.put("loai_xe", cleanType);
            obj.put("bai_xe_id", Math.max(1, lotId));
            return obj.toString();
        } catch (Exception e) {
            return cleanPlate;
        }
    }

    public static Bitmap generateQrBitmap(@NonNull String content, int sizePx) {
        String payload = content.trim();
        if (payload.isEmpty() || sizePx <= 0) return null;

        try {
            Map<EncodeHintType, Object> hints = new EnumMap<>(EncodeHintType.class);
            hints.put(EncodeHintType.CHARACTER_SET, "UTF-8");
            hints.put(EncodeHintType.MARGIN, 1);

            BitMatrix matrix = new MultiFormatWriter()
                    .encode(payload, BarcodeFormat.QR_CODE, sizePx, sizePx, hints);

            Bitmap bitmap = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888);
            for (int y = 0; y < sizePx; y++) {
                for (int x = 0; x < sizePx; x++) {
                    bitmap.setPixel(x, y, matrix.get(x, y) ? Color.BLACK : Color.WHITE);
                }
            }
            return bitmap;
        } catch (Exception e) {
            return null;
        }
    }
}