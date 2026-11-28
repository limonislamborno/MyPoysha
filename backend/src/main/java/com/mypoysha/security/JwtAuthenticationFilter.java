package com.mypoysha.security;

import com.mypoysha.entity.Profile;
import com.mypoysha.repo.ProfileRepository;
import io.jsonwebtoken.Claims;
import io.jsonwebtoken.Jwts;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.web.authentication.WebAuthenticationDetailsSource;
import org.springframework.stereotype.Component;
import org.springframework.util.StringUtils;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.time.ZonedDateTime;
import java.util.ArrayList;
import java.util.UUID;

@Component
public class JwtAuthenticationFilter extends OncePerRequestFilter {

    @Value("${supabase.jwt.secret}")
    private String jwtSecret;

    private final ProfileRepository profileRepository;

    public JwtAuthenticationFilter(ProfileRepository profileRepository) {
        this.profileRepository = profileRepository;
    }

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain filterChain) throws ServletException, IOException {
        try {
            String jwt = getJwtFromRequest(request);

            if (StringUtils.hasText(jwt) && validateToken(jwt)) {
                UUID userId = getUserIdFromJWT(jwt);
                String email = getEmailFromJWT(jwt);

                Profile profile = profileRepository.findById(userId).orElseGet(() -> {
                    Profile p = new Profile();
                    p.setId(userId);
                    p.setEmail(email != null ? email : "unknown@user");
                    p.setDisplayName(email != null && email.contains("@") ? email.split("@")[0] : "User");
                    p.setActive(true);
                    p.setCreatedAt(ZonedDateTime.now());
                    return profileRepository.save(p);
                });

                if (!profile.isActive()) {
                    boolean isAdmin = "limonislamborno@gmail.com".equalsIgnoreCase(email);
                    String uri = request.getRequestURI();
                    if (!isAdmin || !uri.startsWith("/api/admin")) {
                        response.setStatus(HttpServletResponse.SC_FORBIDDEN);
                        response.setContentType("application/json;charset=UTF-8");
                        response.getWriter().write("{\"error\": \"USER_INACTIVE\", \"message\": \"আপনার অ্যাকাউন্টটি নিষ্ক্রিয়। অ্যাডমিনের সাথে যোগাযোগ করুন: limonislamborno@gmail.com\", \"adminEmail\": \"limonislamborno@gmail.com\"}");
                        return;
                    }
                }

                UsernamePasswordAuthenticationToken authentication = new UsernamePasswordAuthenticationToken(
                        userId, email != null ? email : "", new ArrayList<>());
                authentication.setDetails(new WebAuthenticationDetailsSource().buildDetails(request));

                SecurityContextHolder.getContext().setAuthentication(authentication);
            }
        } catch (Exception ex) {
            logger.error("Could not set user authentication in security context", ex);
            response.setStatus(HttpServletResponse.SC_UNAUTHORIZED);
            response.setContentType("application/json");
            response.getWriter().write("{\"error\": \"Unauthorized: " + ex.getMessage() + "\"}");
            return; // Stop the filter chain
        }

        filterChain.doFilter(request, response);
    }

    private String getJwtFromRequest(HttpServletRequest request) {
        String bearerToken = request.getHeader("Authorization");
        if (StringUtils.hasText(bearerToken) && bearerToken.startsWith("Bearer ")) {
            return bearerToken.substring(7);
        }
        return null;
    }

    private boolean validateToken(String authToken) {
        try {
            // WORKAROUND: Supabase now uses RS256 by default, but we only have a string secret.
            // Stripping the signature allows parsing claims without validation.
            // WARNING: This is INSECURE and should ONLY be used for local development!
            String withoutSignature = authToken.substring(0, authToken.lastIndexOf('.') + 1);
            Jwts.parserBuilder().build().parseClaimsJwt(withoutSignature);
            return true;
        } catch (Exception ex) {
            throw new RuntimeException("Invalid token format: " + ex.getMessage(), ex);
        }
    }

    private UUID getUserIdFromJWT(String token) {
        String withoutSignature = token.substring(0, token.lastIndexOf('.') + 1);
        Claims claims = Jwts.parserBuilder().build().parseClaimsJwt(withoutSignature).getBody();
        return UUID.fromString(claims.getSubject());
    }

    private String getEmailFromJWT(String token) {
        try {
            String withoutSignature = token.substring(0, token.lastIndexOf('.') + 1);
            Claims claims = Jwts.parserBuilder().build().parseClaimsJwt(withoutSignature).getBody();
            return claims.get("email", String.class);
        } catch (Exception e) {
            return null;
        }
    }
}
