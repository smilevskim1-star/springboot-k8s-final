package com.example.finalproject;

import java.util.LinkedHashMap;
import java.util.Map;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class HelloController {

    private final JdbcTemplate jdbc;

    public HelloController(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    /** Hello world endpoint. */
    @GetMapping("/")
    public String hello() {
        return "Hello World from Spring Boot!";
    }

    /** Proves the app is connected to a database and shows which one. */
    @GetMapping("/db")
    public Map<String, Object> db() {
        Map<String, Object> result = new LinkedHashMap<>();
        result.put("connected", jdbc.queryForObject("SELECT 1", Integer.class) == 1);
        result.put("databaseProduct", jdbc.execute(
                (java.sql.Connection c) -> c.getMetaData().getDatabaseProductName()
                        + " " + c.getMetaData().getDatabaseProductVersion()));
        result.put("url", jdbc.execute(
                (java.sql.Connection c) -> c.getMetaData().getURL()));
        result.put("messageCount", jdbc.queryForObject("SELECT COUNT(*) FROM messages", Long.class));
        return result;
    }
}
