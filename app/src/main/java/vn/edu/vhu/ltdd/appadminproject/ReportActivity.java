package vn.edu.vhu.ltdd.appadminproject;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.os.Bundle;
import android.view.View;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.appcompat.app.AppCompatActivity;

import java.util.Calendar;
import java.util.Locale;

public class ReportActivity extends AppCompatActivity {

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_report);

        findViewById(R.id.btnBackReport).setOnClickListener(v -> finish());

        ParkingStore store = new ParkingStore(this);
        long[] lastWeek = {120000, 150000, 140000, 180000, 190000, 220000, 160000};
        long[] thisWeek = {135000, 165000, 190000, 175000, 210000, 245000, 180000};

        // Tự động lấy thứ hôm nay (0 = T2, ..., 6 = CN) và cập nhật doanh thu thực tế vào đúng thứ hôm nay
        int todayIdx = getTodayIndexMonToSun();
        long liveRev = store.getTotalRevenue();
        if (liveRev > 0) {
            thisWeek[todayIdx] = liveRev;
        }

        long sumThis = 0, sumLast = 0;
        for (int i = 0; i < 7; i++) {
            sumThis += thisWeek[i];
            sumLast += lastWeek[i];
        }
        double diffPct = sumLast == 0 ? 0 : ((sumThis - sumLast) * 100.0 / sumLast);
        String trend = diffPct >= 0
                ? String.format(Locale.US, "▲ TĂNG %.1f%%", diffPct)
                : String.format(Locale.US, "▼ GIẢM %.1f%%", Math.abs(diffPct));

        String[] dayNames = {"Thứ 2", "Thứ 3", "Thứ 4", "Thứ 5", "Thứ 6", "Thứ 7", "Chủ Nhật"};

        TextView tvSummary = findViewById(R.id.tvReportSummary);
        tvSummary.setText("Hôm nay: " + dayNames[todayIdx] + " (đang sáng vàng)\n"
                + "GMV tuần này: " + ParkingStore.formatMoney(sumThis) + "\n"
                + "Tuần trước: " + ParkingStore.formatMoney(sumLast) + "  |  " + trend);

        LinearLayout boxLine = findViewById(R.id.boxLineChart);
        boxLine.removeAllViews();
        boxLine.addView(new ThisWeekLineView(this, thisWeek, todayIdx),
                new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));

        LinearLayout boxCompare = findViewById(R.id.boxCompareChart);
        boxCompare.removeAllViews();
        boxCompare.addView(new WeekCompareBarView(this, lastWeek, thisWeek, todayIdx),
                new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
    }

    private int getTodayIndexMonToSun() {
        int dow = Calendar.getInstance().get(Calendar.DAY_OF_WEEK); // Sun=1, Mon=2..Sat=7
        return (dow == Calendar.SUNDAY) ? 6 : (dow - Calendar.MONDAY);
    }

    // Biểu đồ đường tuần này — điểm hôm nay sáng vàng
    private static class ThisWeekLineView extends View {
        private final long[] data;
        private final int todayIdx;
        private final String[] labels = {"T2", "T3", "T4", "T5", "T6", "T7", "CN"};

        ThisWeekLineView(Context ctx, long[] data, int todayIdx) {
            super(ctx);
            this.data = data;
            this.todayIdx = todayIdx;
        }

        @Override
        protected void onDraw(Canvas canvas) {
            super.onDraw(canvas);
            float w = getWidth();
            float h = getHeight();
            float padL = 42f, padR = 42f, padT = 36f, padB = 46f;
            float plotW = w - padL - padR;
            float plotH = h - padT - padB;

            long max = 1;
            for (long v : data) if (v > max) max = v;

            Paint axis = new Paint(Paint.ANTI_ALIAS_FLAG);
            axis.setColor(Color.parseColor("#475569"));
            axis.setStrokeWidth(2f);
            canvas.drawLine(padL, h - padB, w - padR, h - padB, axis);

            Paint line = new Paint(Paint.ANTI_ALIAS_FLAG);
            line.setColor(Color.parseColor("#22C55E"));
            line.setStrokeWidth(5f);

            Paint dotNormal = new Paint(Paint.ANTI_ALIAS_FLAG);
            dotNormal.setColor(Color.parseColor("#38BDF8"));

            Paint dotToday = new Paint(Paint.ANTI_ALIAS_FLAG);
            dotToday.setColor(Color.parseColor("#FACC15"));

            Paint text = new Paint(Paint.ANTI_ALIAS_FLAG);
            text.setTextAlign(Paint.Align.CENTER);
            text.setFakeBoldText(true);
            text.setTextSize(24f);

            float[] xs = new float[7];
            float[] ys = new float[7];
            for (int i = 0; i < 7; i++) {
                xs[i] = padL + (plotW * i / 6f);
                ys[i] = (h - padB) - (data[i] * 1f / max) * plotH;
            }

            for (int i = 0; i < 6; i++) {
                canvas.drawLine(xs[i], ys[i], xs[i + 1], ys[i + 1], line);
            }

            for (int i = 0; i < 7; i++) {
                boolean isToday = (i == todayIdx);
                canvas.drawCircle(xs[i], ys[i], isToday ? 13f : 8f, isToday ? dotToday : dotNormal);

                text.setColor(isToday ? Color.parseColor("#FACC15") : Color.WHITE);
                canvas.drawText((data[i] / 1000) + "k", xs[i], ys[i] - 16f, text);
                canvas.drawText(labels[i], xs[i], h - 14f, text);
            }
        }
    }

    // Biểu đồ cột đôi so sánh Tuần trước (xám/xanh nhạt) vs Tuần này (xanh dương, riêng hôm nay sáng vàng)
    private static class WeekCompareBarView extends View {
        private final long[] lastWeek;
        private final long[] thisWeek;
        private final int todayIdx;
        private final String[] labels = {"T2", "T3", "T4", "T5", "T6", "T7", "CN"};

        WeekCompareBarView(Context ctx, long[] lastWeek, long[] thisWeek, int todayIdx) {
            super(ctx);
            this.lastWeek = lastWeek;
            this.thisWeek = thisWeek;
            this.todayIdx = todayIdx;
        }

        @Override
        protected void onDraw(Canvas canvas) {
            super.onDraw(canvas);
            float w = getWidth();
            float h = getHeight();
            float padL = 24f, padR = 24f, padT = 44f, padB = 46f;
            float plotW = w - padL - padR;
            float plotH = h - padT - padB;

            long max = 1;
            for (int i = 0; i < 7; i++) {
                if (lastWeek[i] > max) max = lastWeek[i];
                if (thisWeek[i] > max) max = thisWeek[i];
            }

            // Chú thích màu trên cùng
            Paint legend = new Paint(Paint.ANTI_ALIAS_FLAG);
            legend.setTextSize(22f);
            legend.setFakeBoldText(true);
            legend.setColor(Color.parseColor("#94A3B8"));
            canvas.drawText("■ Tuần trước", padL, 24f, legend);
            legend.setColor(Color.parseColor("#1F77B4"));
            canvas.drawText("■ Tuần này", padL + 170f, 24f, legend);
            legend.setColor(Color.parseColor("#FACC15"));
            canvas.drawText("■ Hôm nay", padL + 320f, 24f, legend);

            Paint axis = new Paint(Paint.ANTI_ALIAS_FLAG);
            axis.setColor(Color.parseColor("#475569"));
            axis.setStrokeWidth(2f);
            canvas.drawLine(padL, h - padB, w - padR, h - padB, axis);

            Paint pLast = new Paint(Paint.ANTI_ALIAS_FLAG);
            pLast.setColor(Color.parseColor("#94A3B8"));

            Paint pThis = new Paint(Paint.ANTI_ALIAS_FLAG);
            pThis.setColor(Color.parseColor("#1F77B4"));

            Paint pToday = new Paint(Paint.ANTI_ALIAS_FLAG);
            pToday.setColor(Color.parseColor("#FACC15"));

            Paint txt = new Paint(Paint.ANTI_ALIAS_FLAG);
            txt.setTextAlign(Paint.Align.CENTER);
            txt.setFakeBoldText(true);
            txt.setTextSize(22f);

            float groupW = plotW / 7f;
            float barW = groupW * 0.30f;

            for (int i = 0; i < 7; i++) {
                boolean isToday = (i == todayIdx);
                float cx = padL + groupW * i + groupW / 2f;

                float hLast = (lastWeek[i] * 1f / max) * plotH;
                float hThis = (thisWeek[i] * 1f / max) * plotH;

                // Cột tuần trước (trái)
                canvas.drawRect(cx - barW - 3f, (h - padB) - hLast, cx - 3f, h - padB, pLast);
                // Cột tuần này (phải - sáng vàng nếu là thứ hôm nay)
                canvas.drawRect(cx + 3f, (h - padB) - hThis, cx + barW + 3f, h - padB, isToday ? pToday : pThis);

                txt.setColor(isToday ? Color.parseColor("#FACC15") : Color.WHITE);
                canvas.drawText(labels[i], cx, h - 14f, txt);
            }
        }
    }
}