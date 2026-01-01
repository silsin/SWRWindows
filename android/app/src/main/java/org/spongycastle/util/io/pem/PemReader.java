/*
 * PemReader Implementation for FoxVPN
 * Copyright (c) 2025 FoxVPN
 * All rights reserved.
 */

package org.spongycastle.util.io.pem;

import java.io.BufferedReader;
import java.io.IOException;
import java.io.Reader;
import java.util.ArrayList;
import java.util.Base64;
import java.util.List;

public class PemReader {
    private BufferedReader reader;
    
    public PemReader(Reader reader) {
        this.reader = new BufferedReader(reader);
    }
    
    public PemObject readPemObject() throws IOException {
        String line;
        String type = null;
        List<PemHeader> headers = new ArrayList<>();
        StringBuilder content = new StringBuilder();
        boolean inContent = false;
        
        while ((line = reader.readLine()) != null) {
            line = line.trim();
            
            if (line.startsWith("-----BEGIN ")) {
                type = line.substring(11, line.length() - 5);
                inContent = false;
            } else if (line.startsWith("-----END ")) {
                break;
            } else if (line.contains(":") && !inContent) {
                // Header line
                String[] parts = line.split(":", 2);
                if (parts.length == 2) {
                    headers.add(new PemHeader(parts[0].trim(), parts[1].trim()));
                }
            } else if (!line.isEmpty() && !line.startsWith("-----")) {
                inContent = true;
                content.append(line);
            }
        }
        
        if (type == null) {
            return null;
        }
        
        try {
            byte[] data = Base64.getDecoder().decode(content.toString());
            return new PemObject(type, headers, data);
        } catch (IllegalArgumentException e) {
            throw new IOException("Invalid Base64 content in PEM object", e);
        }
    }
    
    public void close() throws IOException {
        if (reader != null) {
            reader.close();
        }
    }
}
