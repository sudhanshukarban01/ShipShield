package com.shipshield;

import java.util.Map;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class VersionController {
    @GetMapping("/api/version")
    public Map<String, String> version(@Value("${app.version}") String version) {
        return Map.of("version", version);
    }
}
