package vn.edu.vhu.ltdd.appadminproject;

import java.util.Map;

import okhttp3.ResponseBody;
import retrofit2.Call;
import retrofit2.http.Body;
import retrofit2.http.GET;
import retrofit2.http.POST;
import retrofit2.http.Path;
import retrofit2.http.Query;

public interface ApiService {

    // Auth
    @POST("api/auth/login")
    Call<ResponseBody> login(@Body Map<String, String> body);

    // Parking map / zones
    @GET("api/parking/map")
    Call<ResponseBody> getParkingMap();

    // Vehicles
    @GET("api/vehicles")
    Call<ResponseBody> getVehicles();

    @GET("api/vehicles")
    Call<ResponseBody> getVehicles(@Query("status") String status, @Query("plate") String plate);

    @POST("api/vehicles/check-in")
    Call<ResponseBody> checkInVehicle(@Body Map<String, Object> body);

    @POST("api/vehicles/{id}/check-out")
    Call<ResponseBody> checkOutVehicle(@Path("id") String id);

    // Staff (ADMIN)
    @GET("api/staff")
    Call<ResponseBody> getStaffList();

    @POST("api/staff")
    Call<ResponseBody> createStaff(@Body Map<String, Object> body);

    // Reports
    @GET("api/reports")
    Call<ResponseBody> getReport();

    @GET("api/reports/summary")
    Call<ResponseBody> getReportSummary(@Query("range") String range);
}