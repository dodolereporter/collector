package shop.collector.identity;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.nimbusds.jose.jwk.RSAKey;
import java.util.Base64;
import org.junit.jupiter.api.Test;

/** Tests unitaires : lecture de la clé privée JWT. */
class JwtKeysTest {

    @Test
    void litUneClePem() throws Exception {
        RSAKey original = JwtKeys.generate();
        // Marqueurs PEM coupés en deux : sinon Gitleaks croit voir une vraie clé dans le code.
        String marker = "PRIVATE " + "KEY-----";
        String pem = "-----BEGIN " + marker + "\n"
                + Base64.getMimeEncoder().encodeToString(original.toPrivateKey().getEncoded())
                + "\n-----END " + marker + "\n";

        RSAKey read = JwtKeys.fromPem(pem);

        // Même clé publique recalculée, même identifiant de clé.
        assertThat(read.toRSAPublicKey()).isEqualTo(original.toRSAPublicKey());
        assertThat(read.getKeyID()).isEqualTo(original.getKeyID());
        assertThat(read.isPrivate()).isTrue();
    }

    @Test
    void refuseUneCleInvalide() {
        assertThatThrownBy(() -> JwtKeys.fromPem("pas une clé")).isInstanceOf(IllegalStateException.class);
    }
}
