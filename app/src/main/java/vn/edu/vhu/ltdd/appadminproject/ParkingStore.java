package vn.edu.vhu.ltdd.appadminproject;

import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.net.Uri;

import androidx.core.content.FileProvider;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.File;
import java.io.FileOutputStream;
import java.nio.charset.StandardCharsets;
import java.text.NumberFormat;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Date;
import java.util.List;
import java.util.Locale;

public class ParkingStore {

    private static final String PREFS = "parking_store_prefs";
    private static final String KEY_TOTAL_SLOTS = "total_slots";
    private static final String KEY_CAR_SLOTS = "car_slots";
    private static final String KEY_CAR_FEE = "car_fee_per_hour";
    private static final String KEY_MOTO_FEE = "moto_fee_per_hour";
    private static final String KEY_BASE_URL = "api_base_url";
    private static final String KEY_VEHICLES = "vehicles_json";
    private static final String KEY_TICKETS = "tickets_json";
    private static final String KEY_LOGS = "logs_json";

    public static class VehicleRecord {
        public String id;
        public String plate;
        public String type; // CAR / MOTO
        public String slotCode;
        public long checkInMillis;
        public boolean inside;
        public long feePaid;
        public String paymentMethod;
    }

    public static class MonthlyTicket {
        public String id;
        public String plate;
        public String owner;
        public String type;
        public int daysLeft;
        public String status; // PENDING / APPROVED / REJECTED
    }

    private final SharedPreferences prefs;

    public ParkingStore(Context context) {
        prefs = context.getApplicationContext().getSharedPreferences(PREFS, Context.MODE_PRIVATE);
        seedIfEmpty();
    }

    private void seedIfEmpty() {
        if (!prefs.contains(KEY_TOTAL_SLOTS)) {
            prefs.edit()
                    .putInt(KEY_TOTAL_SLOTS, 50)
                    .putInt(KEY_CAR_SLOTS, 20)
                    .putLong(KEY_CAR_FEE, 20000L)
                    .putLong(KEY_MOTO_FEE, 5000L)
                    .putString(KEY_BASE_URL, "https://bai-giu-xe.onrender.com/")
                    .apply();
        }
        if (!prefs.contains(KEY_VEHICLES)) {
            long now = System.currentTimeMillis();
            JSONArray arr = new JSONArray();
            arr.put(toVehicleJson("V1", "51G-409.12", "CAR", "A-01", now - 2 * 3600_000L, true, 0L, ""));
            arr.put(toVehicleJson("V2", "59P1-882.34", "MOTO", "B-01", now - 3 * 3600_000L, true, 0L, ""));
            arr.put(toVehicleJson("V3", "60B2-194.55", "MOTO", "B-02", now - 5 * 3600_000L, false, 25000L, "QR"));
            prefs.edit().putString(KEY_VEHICLES, arr.toString()).apply();
        }
        if (!prefs.contains(KEY_TICKETS)) {
            JSONArray arr = new JSONArray();
            arr.put(toTicketJson("T1", "51G-999.99", "Phạm Thị Dung", "CAR", 30, "PENDING"));
            arr.put(toTicketJson("T2", "59A-123.45", "Lê Văn Cường", "CAR", 7, "APPROVED"));
            arr.put(toTicketJson("T3", "59B2-222.22", "Hoàng Văn Em", "MOTO", 42, "APPROVED"));
            prefs.edit().putString(KEY_TICKETS, arr.toString()).apply();
        }
        if (!prefs.contains(KEY_LOGS)) {
            String stamp = new SimpleDateFormat("dd/MM/yyyy HH:mm:ss", Locale.getDefault()).format(new Date());
            JSONArray arr = new JSONArray();
            arr.put("[" + stamp + "] [HỆ THỐNG] Khởi tạo hệ thống bãi 50 chỗ (20 ô tô, 30 xe máy)");
            prefs.edit().putString(KEY_LOGS, arr.toString()).apply();
        }
    }

    public int getTotalSlots() {
        return prefs.getInt(KEY_TOTAL_SLOTS, 50);
    }

    public int getCarSlots() {
        return Math.min(prefs.getInt(KEY_CAR_SLOTS, 20), getTotalSlots());
    }

    public int getMotoSlots() {
        return Math.max(0, getTotalSlots() - getCarSlots());
    }

    public long getCarFeePerHour() {
        return prefs.getLong(KEY_CAR_FEE, 20000L);
    }

    public long getMotoFeePerHour() {
        return prefs.getLong(KEY_MOTO_FEE, 5000L);
    }

    public String getBaseUrl() {
        return prefs.getString(KEY_BASE_URL, "https://bai-giu-xe.onrender.com/");
    }

    public void saveConfig(int totalSlots, int carSlots, long carFee, long motoFee, String baseUrl, String actor) {
        String cleanUrl = baseUrl == null ? "" : baseUrl.trim();
        if (cleanUrl.isEmpty()) {
            cleanUrl = "https://bai-giu-xe.onrender.com/";
        } else if (!cleanUrl.endsWith("/")) {
            cleanUrl = cleanUrl + "/";
        }
        int safeTotal = Math.max(10, totalSlots);
        int safeCar = Math.max(0, Math.min(carSlots, safeTotal));
        long safeCarFee = Math.max(1000L, carFee);
        long safeMotoFee = Math.max(1000L, motoFee);

        prefs.edit()
                .putInt(KEY_TOTAL_SLOTS, safeTotal)
                .putInt(KEY_CAR_SLOTS, safeCar)
                .putLong(KEY_CAR_FEE, safeCarFee)
                .putLong(KEY_MOTO_FEE, safeMotoFee)
                .putString(KEY_BASE_URL, cleanUrl)
                .apply();
        addLogWithActor(actor, "ĐỔI GIÁ", safeTotal + " chỗ, giá ô tô " + formatMoney(safeCarFee) + "/h");
    }

    public List<VehicleRecord> getVehicles() {
        List<VehicleRecord> out = new ArrayList<>();
        try {
            JSONArray arr = new JSONArray(prefs.getString(KEY_VEHICLES, "[]"));
            for (int i = 0; i < arr.length(); i++) {
                JSONObject o = arr.getJSONObject(i);
                VehicleRecord v = new VehicleRecord();
                v.id = o.optString("id");
                v.plate = o.optString("plate");
                v.type = o.optString("type", "MOTO");
                v.slotCode = o.optString("slotCode", "B-01");
                v.checkInMillis = o.optLong("checkInMillis", System.currentTimeMillis());
                v.inside = o.optBoolean("inside", true);
                v.feePaid = o.optLong("feePaid", 0L);
                v.paymentMethod = o.optString("paymentMethod", "");
                out.add(v);
            }
        } catch (Exception ignored) {
        }
        return out;
    }

    public String findFreeSlot(String type) {
        List<VehicleRecord> vehicles = getVehicles();
        List<String> used = new ArrayList<>();
        for (VehicleRecord v : vehicles) {
            if (v.inside) used.add(v.slotCode);
        }
        if ("CAR".equalsIgnoreCase(type)) {
            int max = getCarSlots();
            for (int i = 1; i <= max; i++) {
                String code = String.format(Locale.US, "A-%02d", i);
                if (!used.contains(code)) return code;
            }
        } else {
            int max = getMotoSlots();
            for (int i = 1; i <= max; i++) {
                String code = String.format(Locale.US, "B-%02d", i);
                if (!used.contains(code)) return code;
            }
        }
        return null;
    }

    public VehicleRecord checkIn(String plate, String type, String actor) {
        String cleanPlate = plate.trim().toUpperCase(Locale.ROOT);
        String slot = findFreeSlot(type);
        if (slot == null) throw new IllegalStateException("Hết chỗ trống cho loại xe này");

        List<VehicleRecord> list = getVehicles();
        VehicleRecord v = new VehicleRecord();
        v.id = "V" + System.currentTimeMillis();
        v.plate = cleanPlate;
        v.type = "CAR".equalsIgnoreCase(type) ? "CAR" : "MOTO";
        v.slotCode = slot;
        v.checkInMillis = System.currentTimeMillis();
        v.inside = true;
        v.feePaid = 0L;
        v.paymentMethod = "";
        list.add(0, v);
        saveVehicles(list);
        addLogWithActor(actor, "XE VÀO", "Biển " + cleanPlate + " vào ô " + slot);
        return v;
    }

    public long calculateFee(VehicleRecord v) {
        long hours = Math.max(1L, (System.currentTimeMillis() - v.checkInMillis + 3599_000L) / 3600_000L);
        long rate = "CAR".equalsIgnoreCase(v.type) ? getCarFeePerHour() : getMotoFeePerHour();
        return hours * rate;
    }

    public VehicleRecord checkOut(String plate, String paymentMethod, long fee, String actor) {
        String cleanPlate = plate.trim().toUpperCase(Locale.ROOT);
        List<VehicleRecord> list = getVehicles();
        VehicleRecord target = null;
        for (VehicleRecord v : list) {
            if (v.inside && v.plate.equalsIgnoreCase(cleanPlate)) {
                v.inside = false;
                v.feePaid = fee;
                v.paymentMethod = paymentMethod;
                target = v;
                break;
            }
        }
        if (target != null) {
            saveVehicles(list);
            addLogWithActor(actor, "XE RA", "Biển " + cleanPlate + " (" + paymentMethod + ", " + formatMoney(fee) + ")");
        }
        return target;
    }

    public long getTotalRevenue() {
        long sum = 0L;
        for (VehicleRecord v : getVehicles()) {
            if (!v.inside) sum += v.feePaid;
        }
        return sum;
    }

    public List<MonthlyTicket> getTickets() {
        List<MonthlyTicket> out = new ArrayList<>();
        try {
            JSONArray arr = new JSONArray(prefs.getString(KEY_TICKETS, "[]"));
            for (int i = 0; i < arr.length(); i++) {
                JSONObject o = arr.getJSONObject(i);
                MonthlyTicket t = new MonthlyTicket();
                t.id = o.optString("id");
                t.plate = o.optString("plate");
                t.owner = o.optString("owner");
                t.type = o.optString("type", "CAR");
                t.daysLeft = o.optInt("daysLeft", 30);
                t.status = o.optString("status", "PENDING");
                out.add(t);
            }
        } catch (Exception ignored) {
        }
        return out;
    }

    public void updateTicketStatus(String id, String status, String actor) {
        List<MonthlyTicket> list = getTickets();
        JSONArray arr = new JSONArray();
        for (MonthlyTicket t : list) {
            if (t.id.equals(id)) {
                t.status = status;
                addLogWithActor(actor, "VÉ THÁNG", ("APPROVED".equals(status) ? "DUYỆT" : "TỪ CHỐI") + " vé " + t.plate);
            }
            arr.put(toTicketJson(t.id, t.plate, t.owner, t.type, t.daysLeft, t.status));
        }
        prefs.edit().putString(KEY_TICKETS, arr.toString()).apply();
    }

    public void addTicket(String plate, String owner, String type, int days, String actor) {
        List<MonthlyTicket> list = getTickets();
        MonthlyTicket t = new MonthlyTicket();
        t.id = "T" + System.currentTimeMillis();
        t.plate = plate.trim().toUpperCase(Locale.ROOT);
        t.owner = owner.trim();
        t.type = type;
        t.daysLeft = days;
        t.status = "PENDING";
        list.add(0, t);

        JSONArray arr = new JSONArray();
        for (MonthlyTicket item : list) {
            arr.put(toTicketJson(item.id, item.plate, item.owner, item.type, item.daysLeft, item.status));
        }
        prefs.edit().putString(KEY_TICKETS, arr.toString()).apply();
        addLogWithActor(actor, "VÉ THÁNG", "Tạo vé cho " + t.plate);
    }

    public long[] getWeeklyGmvSeries() {
        long base = Math.max(120_000L, getTotalRevenue());
        long[] weights = {11L, 13L, 12L, 15L, 16L, 19L, 14L};
        long[] series = new long[7];
        for (int i = 0; i < 7; i++) {
            series[i] = (base * weights[i]) / 100L;
        }
        return series;
    }

    public long getCurrentWeekGmv() {
        long sum = 0L;
        for (long v : getWeeklyGmvSeries()) sum += v;
        return sum;
    }

    public long getPreviousWeekGmv() {
        long approvedBonus = 0L;
        for (MonthlyTicket t : getTickets()) {
            if ("APPROVED".equalsIgnoreCase(t.status)) {
                approvedBonus += 450_000L;
            }
        }
        long prev = (long) (getCurrentWeekGmv() * 0.82f) + approvedBonus;
        return Math.max(100_000L, prev);
    }

    public List<String> getLogs() {
        List<String> out = new ArrayList<>();
        try {
            JSONArray arr = new JSONArray(prefs.getString(KEY_LOGS, "[]"));
            for (int i = 0; i < arr.length(); i++) out.add(arr.getString(i));
        } catch (Exception ignored) {
        }
        return out;
    }

    public void addLog(String message) {
        String stamp = new SimpleDateFormat("dd/MM/yyyy HH:mm:ss", Locale.getDefault()).format(new Date());
        String clean = message == null ? "" : message.trim();
        String line = clean.startsWith("[") ? clean : ("[" + stamp + "] " + clean);
        List<String> logs = getLogs();
        logs.add(0, line);
        JSONArray arr = new JSONArray();
        for (int i = 0; i < Math.min(logs.size(), 250); i++) arr.put(logs.get(i));
        prefs.edit().putString(KEY_LOGS, arr.toString()).commit();
    }

    public void addLogWithActor(String actor, String tag, String detail) {
        String who = (actor == null || actor.trim().isEmpty()) ? "system" : actor.trim();
        String type = (tag == null || tag.trim().isEmpty()) ? "THAO TÁC" : tag.trim();
        addLog("[" + type + "] " + who + ": " + (detail == null ? "" : detail.trim()));
    }

    public String buildInvoiceText(VehicleRecord v, long fee, String method) {
        String time = new SimpleDateFormat("dd/MM/yyyy HH:mm", Locale.getDefault()).format(new Date());
        return "=== HOA DON GIU XE ===\n"
                + "Ngay xuat: " + time + "\n"
                + "Bien so: " + v.plate + "\n"
                + "Loai xe: " + ("CAR".equals(v.type) ? "O to" : "Xe may") + "\n"
                + "Vi tri o: " + v.slotCode + "\n"
                + "Thanh toan: " + method + "\n"
                + "Tong phi: " + formatMoney(fee) + "\n"
                + "=======================";
    }

    public void shareInvoiceFile(Context context, String invoiceText, String plate) {
        try {
            File dir = new File(context.getCacheDir(), "invoices");
            if (!dir.exists()) dir.mkdirs();
            File file = new File(dir, "hoadon_" + plate.replaceAll("[^A-Za-z0-9]", "_") + ".txt");
            try (FileOutputStream fos = new FileOutputStream(file)) {
                fos.write(invoiceText.getBytes(StandardCharsets.UTF_8));
            }
            Intent share = new Intent(Intent.ACTION_SEND);
            share.setType("text/plain");
            share.putExtra(Intent.EXTRA_TEXT, invoiceText);
            try {
                Uri uri = FileProvider.getUriForFile(context, context.getPackageName() + ".fileprovider", file);
                share.putExtra(Intent.EXTRA_STREAM, uri);
                share.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
            } catch (Exception ignored) {
            }
            context.startActivity(Intent.createChooser(share, "Xuất / chia sẻ hóa đơn"));
        } catch (Exception e) {
            Intent share = new Intent(Intent.ACTION_SEND);
            share.setType("text/plain");
            share.putExtra(Intent.EXTRA_TEXT, invoiceText);
            context.startActivity(Intent.createChooser(share, "Xuất hóa đơn"));
        }
    }

    public static String formatMoney(long amount) {
        return NumberFormat.getInstance(new Locale("vi", "VN")).format(amount) + " đ";
    }

    private void saveVehicles(List<VehicleRecord> list) {
        JSONArray arr = new JSONArray();
        for (VehicleRecord v : list) {
            arr.put(toVehicleJson(v.id, v.plate, v.type, v.slotCode, v.checkInMillis, v.inside, v.feePaid, v.paymentMethod));
        }
        prefs.edit().putString(KEY_VEHICLES, arr.toString()).apply();
    }

    private JSONObject toVehicleJson(String id, String plate, String type, String slot, long in, boolean inside, long fee, String method) {
        JSONObject o = new JSONObject();
        try {
            o.put("id", id);
            o.put("plate", plate);
            o.put("type", type);
            o.put("slotCode", slot);
            o.put("checkInMillis", in);
            o.put("inside", inside);
            o.put("feePaid", fee);
            o.put("paymentMethod", method);
        } catch (Exception ignored) {
        }
        return o;
    }

    private JSONObject toTicketJson(String id, String plate, String owner, String type, int days, String status) {
        JSONObject o = new JSONObject();
        try {
            o.put("id", id);
            o.put("plate", plate);
            o.put("owner", owner);
            o.put("type", type);
            o.put("daysLeft", days);
            o.put("status", status);
        } catch (Exception ignored) {
        }
        return o;
    }
}