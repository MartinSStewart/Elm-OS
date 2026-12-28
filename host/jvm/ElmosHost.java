import eco.kernel.elm.bytes.ElmBytes;
import eco.runtime.platform.EventLoop;
import eco.runtime.platform.PortHost;
import eco.runtime.platform.Ports;
import java.io.IOException;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.channels.SocketChannel;

/**
 * The Elm program's end of its link to the host when it is eco's JVM build (a jar): what host/link is to
 * the native build and host/protocol/link.js to the JavaScript one. The dev runner
 * (host/dev/src/program.rs) starts {@code java -Deco.port.host=ElmosHost} with its socket as standard
 * input, the only file descriptor Java can take over as a socket, and the same framing
 * (host/protocol/src/link.rs): a kind byte, the length as a little-endian u32, then the bytes. Both
 * ports carry postcard bytes, passed on as they are.
 */
public final class ElmosHost implements PortHost {
    private static final byte TO_HOST = 1;
    private static final byte FROM_HOST = 3;

    @Override
    public void attach() {
        SocketChannel socket;
        try {
            socket = (SocketChannel) System.inheritedChannel();
        } catch (IOException e) {
            throw new IllegalStateException(e);
        }
        if (socket == null) {
            throw new IllegalStateException("standard input isn't the host's socket");
        }
        // The host can always send more, so the program goes on until the host closes the socket.
        EventLoop.acquireHold(EventLoop.HoldKind.HOST, "Elm OS host");
        Ports.subscribe("toHost", (value, typeId) -> {
            int width = ElmBytes.width(value);
            ByteBuffer message = ByteBuffer.allocate(5 + width).order(ByteOrder.LITTLE_ENDIAN);
            message.put(TO_HOST).putInt(width);
            ElmBytes.copyTo(value, message.array(), 5);
            message.rewind();
            try {
                while (message.hasRemaining()) {
                    socket.write(message);
                }
            } catch (IOException e) {
                Runtime.getRuntime().halt(0);
            }
        });
        Thread reader = new Thread(() -> read(socket), "elmos-host");
        reader.setDaemon(true);
        reader.start();
    }

    private static void read(SocketChannel socket) {
        ByteBuffer header = ByteBuffer.allocate(5).order(ByteOrder.LITTLE_ENDIAN);
        try {
            while (fill(socket, header.clear())) {
                byte kind = header.get(0);
                ByteBuffer message = ByteBuffer.allocate(header.getInt(1));
                if (!fill(socket, message)) {
                    break;
                }
                if (kind == FROM_HOST) {
                    Ports.send("fromHost", ElmBytes.wrap(message.array()));
                } else {
                    System.err.println("[elm] a message of kind " + kind + " from the host");
                }
            }
        } catch (IOException e) {
            // The host is gone.
        }
        // When the host goes, so do we.
        Runtime.getRuntime().halt(0);
    }

    /** Whether the buffer could be filled before the socket closed. */
    private static boolean fill(SocketChannel socket, ByteBuffer buffer) throws IOException {
        while (buffer.hasRemaining()) {
            if (socket.read(buffer) < 0) {
                return false;
            }
        }
        return true;
    }
}
