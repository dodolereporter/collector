package shop.collector.identity;

import com.nimbusds.jose.jwk.RSAKey;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.security.oauth2.jose.jws.SignatureAlgorithm;
import org.springframework.security.oauth2.jwt.JwsHeader;
import org.springframework.security.oauth2.jwt.JwtClaimsSet;
import org.springframework.security.oauth2.jwt.JwtEncoder;
import org.springframework.security.oauth2.jwt.JwtEncoderParameters;
import org.springframework.stereotype.Service;

/** Crée les jetons JWT signés (RS256) après une connexion réussie. */
@Service
public class TokenService {

    /** Valeur du claim "iss" : les autres services refusent un jeton avec un autre émetteur. */
    public static final String ISSUER = "collector-identity";

    private final JwtEncoder encoder;
    private final String keyId;
    private final Duration ttl;

    public TokenService(JwtEncoder encoder, RSAKey key, @Value("${collector.jwt.ttl:PT2H}") Duration ttl) {
        this.encoder = encoder;
        this.keyId = key.getKeyID();
        this.ttl = ttl;
    }

    public String issue(UserAccount user) {
        Instant now = Instant.now();
        JwtClaimsSet claims = JwtClaimsSet.builder()
                .issuer(ISSUER)
                .subject(String.valueOf(user.getId()))
                .issuedAt(now)
                .expiresAt(now.plus(ttl))
                .claim("name", user.getDisplayName())
                .claim("email", user.getEmail())
                .claim("roles", List.of(user.getRole()))
                .build();
        JwsHeader header = JwsHeader.with(SignatureAlgorithm.RS256).keyId(keyId).build();
        return encoder.encode(JwtEncoderParameters.from(header, claims)).getTokenValue();
    }

    public long ttlSeconds() {
        return ttl.toSeconds();
    }
}
