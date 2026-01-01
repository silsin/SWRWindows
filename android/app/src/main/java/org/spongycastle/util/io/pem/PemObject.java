/*
 * PemObject Implementation for FoxVPN
 * Copyright (c) 2025 FoxVPN
 * All rights reserved.
 */

package org.spongycastle.util.io.pem;

import java.util.ArrayList;
import java.util.List;

public class PemObject implements PemObjectGenerator {
    private String type;
    private List<PemHeader> headers;
    private byte[] content;
    
    public PemObject(String type, byte[] content) {
        this.type = type;
        this.content = content;
        this.headers = new ArrayList<>();
    }
    
    public PemObject(String type, List<PemHeader> headers, byte[] content) {
        this.type = type;
        this.headers = headers != null ? headers : new ArrayList<>();
        this.content = content;
    }
    
    public String getType() {
        return type;
    }
    
    public List<PemHeader> getHeaders() {
        return headers;
    }
    
    public byte[] getContent() {
        return content;
    }
    
    @Override
    public PemObject generate() throws PemGenerationException {
        return this;
    }
}
