package vn.edu.vhu.ltdd.appadminproject;

public class StaffModel {
    private String name;
    private String shift;
    private String status;

    public StaffModel() {
    }

    public StaffModel(String name, String shift, String status) {
        this.name = name;
        this.shift = shift;
        this.status = status;
    }

    public String getName() {
        return name;
    }

    public String getShift() {
        return shift;
    }

    public String getStatus() {
        return status;
    }

    public void setName(String name) {
        this.name = name;
    }

    public void setShift(String shift) {
        this.shift = shift;
    }

    public void setStatus(String status) {
        this.status = status;
    }
}