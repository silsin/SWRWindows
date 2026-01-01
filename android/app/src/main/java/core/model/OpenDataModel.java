package core.model;

import java.io.InputStream;
import java.io.InputStreamReader;

public class OpenDataModel {

    private InputStreamReader config ;
    private String userName ;
    private String userPassword ;
private  int mode;


    public OpenDataModel(InputStreamReader config , String userName , String userPassword,int vpnMode) {
        this.config = config;
        this.userName = userName;
        this.userPassword = userPassword;
        this.mode = vpnMode;
    }

    public int getMode() {
        return mode;
    }

    public void setMode(int mode) {
        this.mode = mode;
    }

    public InputStreamReader getConfig() {
        return config;
    }

    public String getUserName() {
        return userName;
    }

    public String getUserPassword() {
        return userPassword;
    }

}
