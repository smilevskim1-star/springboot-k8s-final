package com.example.finalproject;

import java.sql.PreparedStatement;
import java.sql.Statement;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.List;
import java.util.Map;

import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.jdbc.support.GeneratedKeyHolder;
import org.springframework.jdbc.support.KeyHolder;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Simple CRUD API that stores rows in the "messages" table. */
@RestController
@RequestMapping("/api/messages")
public class MessageController {

    public record Message(Long id, String content, Instant createdAt) {
    }

    private static final RowMapper<Message> MAPPER = (rs, n) -> new Message(
            rs.getLong("id"),
            rs.getString("content"),
            rs.getTimestamp("created_at").toInstant());

    private final JdbcTemplate jdbc;

    public MessageController(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    @GetMapping
    public List<Message> list() {
        return jdbc.query("SELECT id, content, created_at FROM messages ORDER BY id", MAPPER);
    }

    @GetMapping("/{id}")
    public ResponseEntity<Message> get(@PathVariable("id") long id) {
        List<Message> rows = jdbc.query(
                "SELECT id, content, created_at FROM messages WHERE id = ?", MAPPER, id);
        return rows.isEmpty() ? ResponseEntity.notFound().build() : ResponseEntity.ok(rows.get(0));
    }

    @PostMapping
    public ResponseEntity<Message> create(@RequestBody Map<String, String> body) {
        String content = body.getOrDefault("content", "");
        Instant now = Instant.now();
        KeyHolder keys = new GeneratedKeyHolder();
        jdbc.update(con -> {
            PreparedStatement ps = con.prepareStatement(
                    "INSERT INTO messages (content, created_at) VALUES (?, ?)",
                    Statement.RETURN_GENERATED_KEYS);
            ps.setString(1, content);
            ps.setTimestamp(2, Timestamp.from(now));
            return ps;
        }, keys);
        long id = keys.getKey().longValue();
        return ResponseEntity.status(HttpStatus.CREATED).body(new Message(id, content, now));
    }

    @DeleteMapping("/{id}")
    public ResponseEntity<Void> delete(@PathVariable("id") long id) {
        int deleted = jdbc.update("DELETE FROM messages WHERE id = ?", id);
        return deleted == 0 ? ResponseEntity.notFound().build() : ResponseEntity.noContent().build();
    }
}
