package vn.edu.vhu.ltdd.appadminproject;

import java.util.Map;

import okhttp3.ResponseBody;
import retrofit2.Call;
import retrofit2.http.Body;
import retrofit2.http.DELETE;
import retrofit2.http.GET;
import retrofit2.http.PATCH;
import retrofit2.http.POST;
import retrofit2.http.PUT;
import retrofit2.http.Path;
import retrofit2.http.Query;

public interface ApiService {

    // 1. Đăng nhập / tài khoản
    @POST("api/auth/login")
    Call<ResponseBody> login(@Body Map<String, String> body);

    @GET("api/auth/me")
    Call<ResponseBody> getMe();

    // 2. Người dùng (admin)
    @GET("api/nguoi-dung")
    Call<ResponseBody> getUsers(@Query("vai_tro") String role);

    @PATCH("api/nguoi-dung/{id}/vai-tro")
    Call<ResponseBody> updateUserRole(@Path("id") String id, @Body Map<String, Object> body);

    @DELETE("api/nguoi-dung/{id}")
    Call<ResponseBody> deleteUser(@Path("id") String id);

    // 3. Xe
    @GET("api/xe")
    Call<ResponseBody> getVehicles();

    @POST("api/xe")
    Call<ResponseBody> createVehicle(@Body Map<String, Object> body);

    // 4. Bãi xe, chỗ đỗ, bảng giá
    @GET("api/bai-xe")
    Call<ResponseBody> getParkingLots(@Query("trang_thai") String status);

    @GET("api/bai-xe/{id}/cho-do")
    Call<ResponseBody> getParkingSlots(
            @Path("id") int lotId,
            @Query("trang_thai") String status,
            @Query("loai_xe") String vehicleType
    );

    @POST("api/bai-xe/{id}/cho-do")
    Call<ResponseBody> addParkingSlot(@Path("id") int lotId, @Body Map<String, Object> body);

    @PUT("api/bai-xe/{id}/bang-gia")
    Call<ResponseBody> updatePricing(@Path("id") int lotId, @Body Map<String, Object> body);

    // 5. Đặt chỗ
    @GET("api/dat-cho")
    Call<ResponseBody> getReservations(@Query("trang_thai") String status);

    @PATCH("api/dat-cho/{id}/huy")
    Call<ResponseBody> cancelReservation(@Path("id") int id);

    // 6. Lượt gửi xe (xe vào / ra)
    @GET("api/luot-gui")
    Call<ResponseBody> getSessions(
            @Query("trang_thai") String status,
            @Query("bai_xe_id") Integer lotId,
            @Query("limit") Integer limit,
            @Query("offset") Integer offset
    );

    @POST("api/luot-gui/vao")
    Call<ResponseBody> checkInSession(@Body Map<String, Object> body);

    @POST("api/luot-gui/{id}/ra")
    Call<ResponseBody> checkOutSession(@Path("id") int sessionId);

    // 7. Vé tháng
    @GET("api/ve-thang")
    Call<ResponseBody> getMonthlyTickets();

    @POST("api/ve-thang")
    Call<ResponseBody> createMonthlyTicket(@Body Map<String, Object> body);

    @PATCH("api/ve-thang/{id}/huy")
    Call<ResponseBody> cancelMonthlyTicket(@Path("id") int id);

    // 8. Thống kê
    @GET("api/thong-ke/tong-quan")
    Call<ResponseBody> getOverviewStats();

    @GET("api/thong-ke/doanh-thu")
    Call<ResponseBody> getRevenueStats(@Query("so_ngay") int days);

    @GET("api/thong-ke/luot-gui-theo-bai")
    Call<ResponseBody> getStatsByLot();
}