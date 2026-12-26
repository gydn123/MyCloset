import javax.crypto.KeyGenerator;
import java.io.ByteArrayInputStream;
import java.nio.ByteBuffer;
import java.nio.channels.FileChannel;
import java.nio.channels.FileLock;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.LinkOption;
import java.nio.file.Path;
import java.nio.file.StandardOpenOption;
import java.util.Arrays;
import java.util.Base64;
import java.util.Properties;

// 실행 위치는 backend. JDK 21의 소스 파일 실행 기능을 사용한다.
public class InitJwtKey {
    public static void main(String[] args) throws Exception {
        Path env = Path.of(".env");
        if (!Files.isRegularFile(Path.of("build.gradle"))
                || !Files.isRegularFile(env, LinkOption.NOFOLLOW_LINKS)) {
            throw new IllegalStateException("Run this in backend with an existing, regular .env file.");
        }
        Process git = new ProcessBuilder("git", "check-ignore", "-q", "--", ".env")
                .redirectError(ProcessBuilder.Redirect.INHERIT).start();
        if (git.waitFor() != 0) {
            throw new IllegalStateException("Stop: .env must be ignored and untracked by Git.");
        }

        try (FileChannel channel = FileChannel.open(env, StandardOpenOption.READ,
                StandardOpenOption.WRITE, LinkOption.NOFOLLOW_LINKS);
             FileLock lock = channel.lock()) {
            // 같은 파일에 키를 두 번 쓰지 않는다. DB 접속 정보는 다시 저장하지 않는다.
            if (channel.size() > 1024 * 1024) {
                throw new IllegalStateException("Unexpected .env file size.");
            }
            ByteBuffer input = ByteBuffer.allocate((int) channel.size());
            while (input.hasRemaining()) {
                if (channel.read(input) < 0) {
                    throw new IllegalStateException("Could not read .env.");
                }
            }
            byte[] bytes = input.array();
            Properties props = new Properties();
            int offset = bytes.length >= 3 && bytes[0] == (byte) 0xef && bytes[1] == (byte) 0xbb
                    && bytes[2] == (byte) 0xbf ? 3 : 0;
            props.load(new ByteArrayInputStream(bytes, offset, bytes.length - offset));
            Arrays.fill(bytes, (byte) 0);
            if (props.containsKey("JWT_SECRET_BASE64")) {
                if (props.getProperty("JWT_SECRET_BASE64").isBlank()) {
                    throw new IllegalStateException("Remove the empty JWT_SECRET_BASE64 line in .env first.");
                }
                System.out.println("JWT_SECRET_BASE64 already exists. No changes.");
                return;
            }
            props.clear();
            KeyGenerator generator = KeyGenerator.getInstance("HmacSHA256");
            generator.init(256);
            byte[] secret = generator.generateKey().getEncoded();
            byte[] encoded = Base64.getEncoder().encode(secret);
            Arrays.fill(secret, (byte) 0);
            String newline = System.lineSeparator();
            byte[] prefix = (newline + newline + "JWT_SECRET_BASE64=").getBytes(StandardCharsets.US_ASCII);
            ByteBuffer line = ByteBuffer.allocate(prefix.length + encoded.length + newline.length());
            line.put(prefix).put(encoded).put(newline.getBytes(StandardCharsets.US_ASCII)).flip();
            Arrays.fill(encoded, (byte) 0);
            try {
                channel.position(channel.size());
                while (line.hasRemaining()) {
                    channel.write(line);
                }
                channel.force(true);
            } finally {
                Arrays.fill(line.array(), (byte) 0);
            }
        }
        System.out.println("Created JWT_SECRET_BASE64 in backend/.env. Keep this file private.");
    }
}
