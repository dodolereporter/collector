package shop.collector.identity;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;

/** Crée le compte administrateur au démarrage, si ADMIN_EMAIL et ADMIN_PASSWORD sont donnés. */
@Component
public class AdminAccountInitializer implements ApplicationRunner {

    private static final Logger LOG = LoggerFactory.getLogger(AdminAccountInitializer.class);

    private final UserRepository users;
    private final PasswordEncoder passwordEncoder;
    private final String email;
    private final String password;

    public AdminAccountInitializer(UserRepository users, PasswordEncoder passwordEncoder,
            @Value("${collector.admin.email:}") String email, @Value("${collector.admin.password:}") String password) {
        this.users = users;
        this.passwordEncoder = passwordEncoder;
        this.email = email;
        this.password = password;
    }

    @Override
    public void run(ApplicationArguments args) {
        if (email.isBlank() || password.isBlank()) {
            return;
        }
        String normalized = AuthController.normalize(email);
        if (!users.existsByEmail(normalized)) {
            users.save(new UserAccount(normalized, passwordEncoder.encode(password), "Administrateur",
                    UserAccount.ROLE_ADMIN));
            LOG.info("Compte administrateur créé");
        }
    }
}
