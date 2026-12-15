package com.shipshield;

import java.util.Map;

import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertEquals;

class VersionControllerTest {

    @Test
    void shouldReturnTheSuppliedVersion() {

        VersionController controller = new VersionController();

        Map<String, String> response =
                controller.version("1.2.3");

        assertEquals(Map.of("version", "1.2.3"), response);
    }
}