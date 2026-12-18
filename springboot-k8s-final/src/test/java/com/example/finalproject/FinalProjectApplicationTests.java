package com.example.finalproject;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.Map;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.client.TestRestTemplate;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;

/** Starts the whole app on a random port (H2 database) and calls it over HTTP. */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
class FinalProjectApplicationTests {

    @Autowired
    private TestRestTemplate http;

    @Test
    void helloWorld() {
        assertThat(http.getForObject("/", String.class)).isEqualTo("Hello World from Spring Boot!");
    }

    @Test
    void databaseIsConnected() {
        Map<?, ?> db = http.getForObject("/db", Map.class);
        assertThat(db.get("connected")).isEqualTo(true);
    }

    @Test
    void createAndReadMessage() {
        ResponseEntity<Map> created = http.postForEntity(
                "/api/messages", Map.of("content", "hello db"), Map.class);
        assertThat(created.getStatusCode()).isEqualTo(HttpStatus.CREATED);
        Object id = created.getBody().get("id");

        ResponseEntity<Map> fetched = http.getForEntity("/api/messages/" + id, Map.class);
        assertThat(fetched.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(fetched.getBody().get("content")).isEqualTo("hello db");
    }
}
