import javax.smartcardio.*;
import java.nio.charset.StandardCharsets;
import java.security.SecureRandom;
import java.util.Arrays;

/**
 * Diagnostic and personalization tester for TapatMFAApplet v2.0 (Lean) over PC/SC:
 * verifies `TPT4` handshake, 117-byte `TCW2` storage & `SELECT P2=0x01` fast read,
 * forged payload rejection (`0x6982`), mutual Turing proof (`0x88`), `GET DATA P1=0x03`
 * hardware telemetry (`v2.0`, `writeCounter`, `authCounter`), and factory identity restore.
 */
public class test_applet_pcsc {

    static final byte[] APPLET_AID = new byte[] {
        (byte)0xF0, 0x74, 0x61, 0x70, 0x61, 0x74, 0x61, 0x6E, 0x01, 0x01
    };

    static final byte[] TURING_KEY = new byte[] {
        (byte)0x54, (byte)0x41, (byte)0x50, (byte)0x41,
        (byte)0x54, (byte)0x5F, (byte)0x54, (byte)0x55,
        (byte)0x52, (byte)0x49, (byte)0x4E, (byte)0x47,
        (byte)0x5F, (byte)0x4B, (byte)0x45, (byte)0x59
    };

    static byte[] initTuringTape(byte[] nonce) {
        byte[] state = new byte[8];
        for (int j = 0; j < 8; j++) {
            int k1 = TURING_KEY[j] & 0xFF;
            int k2 = TURING_KEY[j + 8] & 0xFF;
            int n = nonce[j] & 0xFF;
            state[j] = (byte)(((k1 ^ n ^ k2) + (j * 29) + 0x3D) & 0xFF);
        }
        return state;
    }

    static byte[][] runTuringTape(byte[] input, byte[] nonce, boolean encode) {
        byte[] data = Arrays.copyOf(input, input.length);
        byte[] state = initTuringTape(nonce);

        for (int i = 0; i < data.length; i++) {
            int idx = i & 7;
            int s = state[idx] & 0xFF;
            int sNext = state[(idx + 3) & 7] & 0xFF;
            int k = TURING_KEY[i & 15] & 0xFF;
            int n = nonce[idx] & 0xFF;
            int ki = ((s + sNext + k + i + 0x5A) ^ n) & 0xFF;

            int inByte = data[i] & 0xFF;
            int outByte = (inByte ^ ki) & 0xFF;
            int plain = encode ? inByte : outByte;
            data[i] = (byte) outByte;

            int k2 = TURING_KEY[(i + plain) & 15] & 0xFF;
            state[idx] = (byte) ((((s ^ plain) + k2 + ki) ^ (plain << 2)) & 0xFF);
        }

        byte[] mac = new byte[] {
            (byte)((state[0] ^ state[4] ^ 0x54) & 0xFF),
            (byte)((state[1] ^ state[5] ^ 0x50) & 0xFF),
            (byte)((state[2] ^ state[6] ^ 0x54) & 0xFF),
            (byte)((state[3] ^ state[7] ^ 0x34) & 0xFF)
        };
        return new byte[][] { data, mac };
    }

    static byte[] encodeTuringFrame(byte[] plain) {
        byte[] nonce = new byte[8];
        new SecureRandom().nextBytes(nonce);
        byte[][] res = runTuringTape(plain, nonce, true);
        byte[] cipher = res[0];
        byte[] mac = res[1];

        byte[] frame = new byte[14 + cipher.length];
        frame[0] = (byte)'T';
        frame[1] = (byte)'M';
        System.arraycopy(nonce, 0, frame, 2, 8);
        System.arraycopy(mac, 0, frame, 10, 4);
        System.arraycopy(cipher, 0, frame, 14, cipher.length);
        return frame;
    }

    static byte[] decodeTuringFrame(byte[] frame) {
        if (frame.length <= 14 || frame[0] != (byte)'T' || frame[1] != (byte)'M') {
            throw new IllegalArgumentException("Invalid Turing Frame header!");
        }
        byte[] nonce = Arrays.copyOfRange(frame, 2, 10);
        byte[] expectedMac = Arrays.copyOfRange(frame, 10, 14);
        byte[] cipher = Arrays.copyOfRange(frame, 14, frame.length);

        byte[][] res = runTuringTape(cipher, nonce, false);
        byte[] plain = res[0];
        byte[] actualMac = res[1];
        if (!Arrays.equals(expectedMac, actualMac)) {
            throw new SecurityException("Turing Composition MAC verification failed!");
        }
        return plain;
    }

    static void requireTrue(boolean cond, String msg) {
        if (!cond) {
            throw new AssertionError("FAILED: " + msg);
        }
    }

    public static void main(String[] args) {
        try {
            System.out.println("=================================================");
            System.out.println("Tapatan J3R150 Applet v2.0 Hardware Verification");
            System.out.println("=================================================");

            TerminalFactory tf = TerminalFactory.getDefault();
            if (tf.terminals().list().isEmpty()) {
                throw new IllegalStateException("No smart card readers found!");
            }

            CardTerminal terminal = tf.terminals().list().get(0);
            System.out.println("Reader: " + terminal.getName());
            if (!terminal.isCardPresent()) {
                throw new IllegalStateException("No card inserted in reader!");
            }

            Card card = terminal.connect("*");
            System.out.println("Card connected. ATR: " + bytesToHex(card.getATR().getBytes()));
            CardChannel channel = card.getBasicChannel();

            // 1. SELECT Applet (verify "TPT4" handshake + 8B nonce)
            System.out.println("\n[1] Selecting TapatMFAApplet (P2=0x00)...");
            ResponseAPDU selectResp = channel.transmit(
                new CommandAPDU(0x00, 0xA4, 0x04, 0x00, APPLET_AID, 256)
            );
            byte[] selectData = selectResp.getData();
            System.out.println("SELECT SW=0x" + Integer.toHexString(selectResp.getSW()).toUpperCase() +
                " Handshake=" + bytesToHex(selectData));
            requireTrue(selectResp.getSW() == 0x9000, "SELECT SW 9000");
            requireTrue(selectData.length >= 12 &&
                selectData[0] == 'T' && selectData[1] == 'P' &&
                selectData[2] == 'T' && selectData[3] == '4', "TPT4 handshake");

            // 2. STORE DATA (P1=01) with 117-byte TCW2 JSON envelope & GET DATA (P1=01)
            System.out.println("\n[2] Testing 117-byte TCW2 Envelope STORE DATA (P1=01) + GET DATA (P1=01)...");
            String dummyBase64 = "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA";
            String tcw2Json = "{\"t\":\"TAPAT_JCOP4_8821\",\"w\":\"" + dummyBase64 + "\"}";
            requireTrue(tcw2Json.length() == 117 && tcw2Json.charAt(2) == 't', "TCW2 117B + index 2 == 't'");
            byte[] tcw2Frame = encodeTuringFrame(tcw2Json.getBytes(StandardCharsets.UTF_8));
            ResponseAPDU storeTcw2 = channel.transmit(
                new CommandAPDU(0x00, 0xE2, 0x01, 0x00, tcw2Frame)
            );
            System.out.println("STORE DATA (P1=01) SW=0x" + Integer.toHexString(storeTcw2.getSW()).toUpperCase());
            requireTrue(storeTcw2.getSW() == 0x9000, "STORE TCW2 SW 9000");

            ResponseAPDU getTcw2 = channel.transmit(
                new CommandAPDU(0x00, 0xCA, 0x01, 0x00, 256)
            );
            System.out.println("GET DATA (P1=01) SW=0x" + Integer.toHexString(getTcw2.getSW()).toUpperCase());
            requireTrue(getTcw2.getSW() == 0x9000, "GET DATA P1=01 SW 9000");
            String fastDecoded = new String(decodeTuringFrame(getTcw2.getData()), StandardCharsets.UTF_8);
            System.out.println("GET DATA P1=01 decoded: " + fastDecoded);
            requireTrue(tcw2Json.equals(fastDecoded), "GET DATA returned exact 117-byte TCW2 JSON");

            ResponseAPDU fastSelect = channel.transmit(
                new CommandAPDU(0x00, 0xA4, 0x04, 0x01, APPLET_AID, 256)
            );
            System.out.println("SELECT (P2=01) Case 4 SW=0x" + Integer.toHexString(fastSelect.getSW()).toUpperCase() +
                " (T=0 reader may return 6700/9000; ISO-DEP T=CL returns 9000)");
            if (fastSelect.getSW() == 0x9000) {
                String selDecoded = new String(decodeTuringFrame(fastSelect.getData()), StandardCharsets.UTF_8);
                requireTrue(tcw2Json.equals(selDecoded), "SELECT P2=01 returned exact 117-byte TCW2 JSON");
            }

            // 3. Forged / unencoded STORE DATA rejection
            System.out.println("\n[3] Verifying Applet Rejects Forged/Unencoded Data...");
            byte[] fakeData = "{\"cardId\":\"FAKE\"}".getBytes(StandardCharsets.UTF_8);
            ResponseAPDU fakeResp = channel.transmit(new CommandAPDU(0x00, 0xE2, 0x01, 0x00, fakeData));
            System.out.println("Forged STORE DATA SW=0x" + Integer.toHexString(fakeResp.getSW()).toUpperCase());
            requireTrue(fakeResp.getSW() == 0x6982, "Forged STORE DATA must return 0x6982");

            // 4. INTERNAL AUTHENTICATE (mutual Turing proof)
            System.out.println("\n[4] Testing Turing INTERNAL AUTHENTICATE (INS 0x88)...");
            ResponseAPDU chalResp = channel.transmit(new CommandAPDU(0x00, 0x84, 0x00, 0x00, 8));
            requireTrue(chalResp.getSW() == 0x9000 && chalResp.getData().length == 8, "GET CHALLENGE 8B");
            byte[] combinedChallenge = new byte[16];
            System.arraycopy(chalResp.getData(), 0, combinedChallenge, 0, 8);
            for (int i = 8; i < 16; i++) combinedChallenge[i] = (byte)(0x42 + i);
            byte[] encodedChallenge = encodeTuringFrame(combinedChallenge);
            ResponseAPDU authResp = channel.transmit(new CommandAPDU(0x00, 0x88, 0x00, 0x00, encodedChallenge));
            requireTrue(authResp.getSW() == 0x9000, "INTERNAL AUTH SW 9000");
            byte[] decodedProof = decodeTuringFrame(authResp.getData());
            requireTrue(Arrays.equals(combinedChallenge, decodedProof), "Mutual challenge proof matches");
            System.out.println("[SUCCESS] Mutual Turing proof verified (" + decodedProof.length + "B)");

            // 5. v2.0 Hardware Telemetry (GET DATA P1=0x03)
            System.out.println("\n[5] Testing Applet v2.0 Hardware Telemetry (GET DATA P1=03)...");
            ResponseAPDU telResp = channel.transmit(new CommandAPDU(0x00, 0xCA, 0x03, 0x00, 256));
            requireTrue(telResp.getSW() == 0x9000, "Telemetry GET DATA P1=03 SW 9000");
            byte[] tel = decodeTuringFrame(telResp.getData());
            requireTrue(tel.length == 8 && tel[0] == 2 && tel[1] == 0, "Applet version 2.0 telemetry");
            int pinTries = tel[3] & 0xFF;
            int writeCount = ((tel[4] & 0xFF) << 8) | (tel[5] & 0xFF);
            int authCount = ((tel[6] & 0xFF) << 8) | (tel[7] & 0xFF);
            System.out.println("Telemetry v" + (tel[0] & 0xFF) + "." + (tel[1] & 0xFF) +
                " | flags=0x" + String.format("%02X", tel[2] & 0xFF) +
                " | pinTries=" + pinTries +
                " | writes=" + writeCount + " | auths=" + authCount);
            requireTrue(pinTries == 5 && writeCount >= 1 && authCount >= 1, "Telemetry counters valid");

            // 6. Restore clean unprovisioned factory identity onto P1=0x01 for app binding
            System.out.println("\n[6] Restoring clean factory identity onto P1=01...");
            String cleanFactoryJson = "{\"tapatan_id\":\"TAPAT_JCOP4_8821\"}";
            byte[] factoryFrame = encodeTuringFrame(cleanFactoryJson.getBytes(StandardCharsets.UTF_8));
            ResponseAPDU restoreResp = channel.transmit(new CommandAPDU(0x00, 0xE2, 0x01, 0x00, factoryFrame));
            requireTrue(restoreResp.getSW() == 0x9000, "Factory restore SW 9000");

            System.out.println("\n=================================================");
            System.out.println("ALL APPLET v2.0 HARDWARE & SECURITY CHECKS PASSED!");
            System.out.println("=================================================");

            card.disconnect(false);
        } catch (Throwable e) {
            e.printStackTrace();
            System.exit(1);
        }
    }

    static String bytesToHex(byte[] bytes) {
        StringBuilder sb = new StringBuilder();
        for (byte b : bytes) {
            sb.append(String.format("%02X ", b));
        }
        return sb.toString().trim();
    }
}
