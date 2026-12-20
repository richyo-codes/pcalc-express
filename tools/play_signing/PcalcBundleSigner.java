import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.PrivateKey;
import java.security.Provider;
import java.security.PublicKey;
import java.security.SignatureException;
import java.security.SignatureSpi;
import java.security.cert.CertificateFactory;
import java.security.cert.X509Certificate;
import java.util.List;
import java.util.zip.ZipFile;
import jdk.security.jarsigner.JarSigner;

public class PcalcBundleSigner {
    private record PivKey(Path certificate, Path scratch, Path helper) implements PrivateKey {
        public String getAlgorithm() { return "RSA"; }
        public String getFormat() { return null; }
        public byte[] getEncoded() { return null; }
    }

    public static final class PivSignature extends SignatureSpi {
        private final ByteArrayOutputStream data = new ByteArrayOutputStream();
        private PivKey key;

        protected void engineInitSign(PrivateKey privateKey) {
            key = (PivKey) privateKey;
            data.reset();
        }
        protected void engineUpdate(byte value) { data.write(value); }
        protected void engineUpdate(byte[] values, int offset, int length) {
            data.write(values, offset, length);
        }
        protected byte[] engineSign() throws SignatureException {
            Path input = key.scratch().resolve("signature-input");
            Path output = key.scratch().resolve("signature-output");
            try {
                Files.write(input, data.toByteArray());
                var process = new ProcessBuilder(
                    "/usr/bin/python3", key.helper().toString(),
                    key.certificate().toString(), input.toString(), output.toString()
                ).inheritIO().start();
                if (process.waitFor() != 0) {
                    throw new SignatureException("YubiKey signing failed.");
                }
                return Files.readAllBytes(output);
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
                throw new SignatureException(e);
            } catch (IOException e) {
                throw new SignatureException(e);
            }
        }
        protected void engineInitVerify(PublicKey unused) { throw new UnsupportedOperationException(); }
        protected boolean engineVerify(byte[] unused) { throw new UnsupportedOperationException(); }
        protected Object engineGetParameter(String unused) { throw new UnsupportedOperationException(); }
        protected void engineSetParameter(String unused, Object value) { throw new UnsupportedOperationException(); }
    }

    public static void main(String[] args) throws Exception {
        Path certificatePath = Path.of(args[2]);
        var factory = CertificateFactory.getInstance("X.509");
        X509Certificate certificate;
        try (var input = Files.newInputStream(certificatePath)) {
            certificate = (X509Certificate) factory.generateCertificate(input);
        }
        var provider = new Provider("PCalcPIV", "1", "PCalc PIV archive signing") {};
        provider.put("Signature.SHA256withRSA", PivSignature.class.getName());
        var signer = new JarSigner.Builder(
            new PivKey(certificatePath, Path.of(args[3]), Path.of(args[4])),
            factory.generateCertPath(List.of(certificate))
        ).digestAlgorithm("SHA-256")
         .signatureAlgorithm("SHA256withRSA", provider)
         .signerName("UPLOAD")
         .build();
        try (var unsigned = new ZipFile(args[0]);
             var signed = Files.newOutputStream(Path.of(args[1]))) {
            signer.sign(unsigned, signed);
        }
    }
}
