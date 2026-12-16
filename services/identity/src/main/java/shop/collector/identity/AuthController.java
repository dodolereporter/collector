package shop.collector.identity;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.util.Locale;
import java.util.Map;
import com.nimbusds.jose.jwk.JWKSet;
import com.nimbusds.jose.jwk.RSAKey;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/api/auth")
public class AuthController {

    public record RegisterRequest(
            @NotBlank @Email @Size(max = 254) String email,
            // 72 = limite de BCrypt
            @NotBlank @Size(min = 8, max = 72) String password,
            @NotBlank @Size(max = 50) String displayName) {
    }

    public record LoginRequest(@NotBlank String email, @NotBlank String password) {
    }

    public record UserView(String id, String email, String displayName, String role) {
        static UserView of(UserAccount u) {
            return new UserView(String.valueOf(u.getId()), u.getEmail(), u.getDisplayName(), u.getRole());
        }
    }

    public record TokenResponse(String token, String tokenType, long expiresIn) {
    }

    private final UserRepository users;
    private final PasswordEncoder passwordEncoder;
    private final TokenService tokens;
    private final EventPublisher events;
    private final RSAKey signingKey;
    // Hash factice : la connexion prend le même temps si l'e-mail n'existe pas
    // (on ne révèle pas quels comptes existent).
    private final String dummyHash;

    public AuthController(UserRepository users, PasswordEncoder passwordEncoder, TokenService tokens,
            EventPublisher events, RSAKey signingKey) {
        this.users = users;
        this.passwordEncoder = passwordEncoder;
        this.tokens = tokens;
        this.events = events;
        this.signingKey = signingKey;
        this.dummyHash = passwordEncoder.encode("mot-de-passe-factice");
    }

    @PostMapping("/register")
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    public UserView register(@Valid @RequestBody RegisterRequest request) {
        String email = normalize(request.email());
        if (users.existsByEmail(email)) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Un compte existe déjà avec cet e-mail");
        }
        UserAccount user = users.save(new UserAccount(email, passwordEncoder.encode(request.password()),
                request.displayName().trim(), UserAccount.ROLE_USER));
        events.userRegistered(user);
        return UserView.of(user);
    }

    @PostMapping("/login")
    public TokenResponse login(@Valid @RequestBody LoginRequest request) {
        UserAccount user = users.findByEmail(normalize(request.email())).orElse(null);
        String hash = user != null ? user.getPasswordHash() : dummyHash;
        boolean ok = passwordEncoder.matches(request.password(), hash);
        if (user == null || !ok) {
            // Même message dans les deux cas (pas d'indice pour un attaquant).
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "E-mail ou mot de passe incorrect");
        }
        return new TokenResponse(tokens.issue(user), "Bearer", tokens.ttlSeconds());
    }

    @GetMapping("/me")
    public UserView me(@AuthenticationPrincipal Jwt jwt) {
        return users.findById(Long.valueOf(jwt.getSubject())).map(UserView::of)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Compte introuvable"));
    }

    /** Clé publique au format JWK : les autres services l'utilisent pour vérifier les jetons. */
    @GetMapping("/jwks")
    public Map<String, Object> jwks() {
        return new JWKSet(signingKey.toPublicJWK()).toJSONObject();
    }

    static String normalize(String email) {
        return email.trim().toLowerCase(Locale.ROOT);
    }
}
