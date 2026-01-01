/*
 * PemHeader Implementation for FoxVPN
 * Copyright (c) 2025 FoxVPN
 * All rights reserved.
 */

package org.spongycastle.util.io.pem;

public class PemHeader {
    private String name;
    private String value;
    
    public PemHeader(String name, String value) {
        this.name = name;
        this.value = value;
    }
    
    public String getName() {
        return name;
    }
    
    public String getValue() {
        return value;
    }
}
