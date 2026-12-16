package com.wwt2.xprinterhotspotlab;

import java.io.BufferedReader;
import java.io.File;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.StandardCopyOption;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayDeque;
import java.util.EnumMap;
import java.util.HashMap;
import java.util.Locale;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.regex.Pattern;

/** App-private, non-backed-up diagnostic events. Callers pass fixed labels and counters only. */
final class LabJournal {
    enum Channel { CONNECTION, PRINT }

    private static final int LIMIT = 240;
    private static final DateTimeFormatter CLOCK = DateTimeFormatter.ofPattern("dd/MM HH:mm:ss", Locale.ROOT);
    private static final AtomicInteger NEXT = new AtomicInteger((int) (System.currentTimeMillis() % 10000));
    private static final Pattern PRIVATE = Pattern.compile(
            "(?iu)(?:ssid|wifi|password|passphrase|mật khẩu|tên mạng|qr)\\s*[:=]");
    private static final Pattern ADDRESS = Pattern.compile(
            "(?i)(?:[a-f0-9]{2}[:-]){5}[a-f0-9]{2}|(?:[0-9]{1,3}\\.){3}[0-9]{1,3}|(?:[a-f0-9]{0,4}:){2,7}[a-f0-9]{0,4}");
    private static final ExecutorService WRITER = Executors.newSingleThreadExecutor(task -> {
        Thread thread = new Thread(task, "LabJournal");
        thread.setDaemon(true);
        return thread;
    });
    // Shared across Activity recreations. Neither entries nor the writer retain Activity references.
    private static final HashMap<File, History> STORE = new HashMap<>();
    private final EnumMap<Channel, History> channels = new EnumMap<>(Channel.class);

    LabJournal(File noBackupFilesDir) {
        synchronized (STORE) {
            for (Channel channel : Channel.values()) {
                File file = new File(noBackupFilesDir, "lab-" + channel.name() + ".log");
                channels.put(channel, STORE.computeIfAbsent(file, History::new));
            }
        }
    }

    Entry start(Channel channel, String fixedLabel) {
        Entry entry = new Entry(channels.get(channel));
        entry.add(fixedLabel);
        return entry;
    }

    String read(Channel channel) { return channels.get(channel).read(); }
    boolean clear(Channel channel) { return channels.get(channel).clear(); }

    static final class Entry {
        private final History history;
        private final long start = System.nanoTime();
        private final int id = NEXT.getAndIncrement() % 10000;

        private Entry(History history) { this.history = history; }

        void add(String fixedMessage) {
            String value = fixedMessage == null ? "" : fixedMessage;
            if (PRIVATE.matcher(value).find()) value = "[đã ẩn]";
            value = ADDRESS.matcher(value).replaceAll("[ẩn]").replaceAll("[\\p{Cc}\\p{Zl}\\p{Zp}]", " ");
            long elapsed = (System.nanoTime() - start) / 1_000_000L;
            history.add(CLOCK.format(LocalDateTime.now()) + " #" + id + " +" + elapsed + " ms · "
                    + value.substring(0, Math.min(value.length(), 200)));
        }
    }

    private static final class History {
        private final File file, temporary;
        private final ArrayDeque<String> rows = new ArrayDeque<>();
        private boolean queued, storageError;

        History(File file) {
            this.file = file;
            temporary = new File(file.getParentFile(), file.getName() + ".tmp");
            try {
                if (!file.exists()) return;
                try (BufferedReader reader = Files.newBufferedReader(file.toPath(), StandardCharsets.UTF_8)) {
                    String line;
                    while (rows.size() < LIMIT && (line = reader.readLine()) != null) rows.addLast(line);
                }
            } catch (IOException | RuntimeException unavailable) {
                storageError = true;
            }
        }

        synchronized void add(String line) {
            if (rows.size() == LIMIT) rows.removeLast();
            rows.addFirst(line);
            if (queued) return;
            queued = true;
            try {
                WRITER.execute(this::save);
            } catch (RuntimeException unavailable) {
                queued = false;
                storageError = true;
            }
        }

        // Serialize replace and clear to prevent a queued write resurrecting deleted history.
        private synchronized void save() {
            queued = false;
            if (rows.isEmpty()) return;
            try {
                Files.write(temporary.toPath(), rows, StandardCharsets.UTF_8);
                Files.move(temporary.toPath(), file.toPath(), StandardCopyOption.ATOMIC_MOVE,
                        StandardCopyOption.REPLACE_EXISTING);
                storageError = false;
            } catch (IOException | RuntimeException unavailable) {
                storageError = true;
            }
        }

        synchronized String read() {
            return (storageError ? "Lỗi lưu nhật ký trên máy.\n" : "") + String.join("\n", rows);
        }

        synchronized boolean clear() {
            try {
                Files.deleteIfExists(temporary.toPath());
                Files.deleteIfExists(file.toPath());
                rows.clear();
                storageError = false;
                return true;
            } catch (IOException | RuntimeException unavailable) {
                storageError = true;
                return false;
            }
        }
    }
}
