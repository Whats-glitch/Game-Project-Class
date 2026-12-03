#include "game.hpp"

#include <algorithm>
#include <cmath>
#include <cstdlib>

namespace gk {

namespace {

constexpr float kPi = 3.14159265358979323846f;
constexpr float kMaxBounceAngle = 52.0f * (kPi / 180.0f);
constexpr float kMaxBallSpeed = 900.0f;
constexpr float kGoalLineInset = 18.0f;

float clampf(float v, float lo, float hi) {
    return std::max(lo, std::min(v, hi));
}

float randUnit() {
    return static_cast<float>(std::rand()) / static_cast<float>(RAND_MAX);
}

} // namespace

Game::Game(const GameConfig& config)
    : config_(config) {
    keeper_.x = config_.keeperX;
    keeper_.width = 24.0f;
    keeper_.height = 112.0f;

    striker_.x = config_.strikerX;
    striker_.width = 24.0f;
    striker_.height = 104.0f;

    resetPositions(true);
    phase_ = MatchPhase::Title;
    bannerText_ = "PRESS SPACE TO KICK OFF";
}

void Game::startNewMatch() {
    playerScore_ = 0;
    enemyScore_ = 0;
    saves_ = 0;
    currentStreak_ = 0;
    bestStreak_ = 0;
    rallyHits_ = 0;
    lastGoalByEnemy_ = false;
    serveToKeeper_ = true;
    particles_.clear();
    resetPositions(true);
    phase_ = MatchPhase::Kickoff;
    phaseTimer_ = 0.75f;
    bannerText_ = "GET READY!";
}

void Game::togglePause() {
    if (phase_ == MatchPhase::Playing) {
        phase_ = MatchPhase::Paused;
        bannerText_ = "PAUSED";
    } else if (phase_ == MatchPhase::Paused) {
        phase_ = MatchPhase::Playing;
        bannerText_.clear();
    }
}

void Game::setDifficulty(Difficulty diff) {
    difficulty_ = diff;
}

void Game::triggerAction() {
    switch (phase_) {
        case MatchPhase::Title:
        case MatchPhase::MatchOver:
            startNewMatch();
            break;
        case MatchPhase::Paused:
            phase_ = MatchPhase::Playing;
            bannerText_.clear();
            break;
        case MatchPhase::Playing:
            togglePause();
            break;
        case MatchPhase::Kickoff:
        case MatchPhase::GoalScored:
            break;
    }
}

void Game::resetPositions(bool serveTowardKeeper) {
    float midY = config_.pitchHeight * 0.5f;
    keeper_.y = midY;
    keeper_.velocityY = 0.0f;
    keeper_.stamina = 1.0f;
    keeper_.diving = false;
    keeper_.kickFlash = 0.0f;

    striker_.y = midY;
    striker_.velocityY = 0.0f;
    striker_.kickFlash = 0.0f;

    ball_.pos = {config_.pitchWidth * 0.5f, midY};
    ball_.speed = baseBallSpeedForDifficulty();
    ball_.powerGlow = 0.0f;

    // Slight vertical angle on kickoff so rallies start lively
    float angle = (randUnit() * 0.6f - 0.3f); // -0.3 .. +0.3 rad
    float dirX = serveTowardKeeper ? -1.0f : 1.0f;
    ball_.vel = {
        dirX * std::cos(angle) * ball_.speed,
        std::sin(angle) * ball_.speed
    };

    trail_.clear();
    rallyHits_ = 0;
    aiTargetOffset_ = 0.0f;
    aiRetargetTimer_ = 0.2f;
}

float Game::strikerSpeedForDifficulty() const {
    switch (difficulty_) {
        case Difficulty::Amateur:    return 330.0f;
        case Difficulty::Pro:        return 455.0f;
        case Difficulty::WorldClass: return 590.0f;
    }
    return 455.0f;
}

float Game::baseBallSpeedForDifficulty() const {
    switch (difficulty_) {
        case Difficulty::Amateur:    return 410.0f;
        case Difficulty::Pro:        return 490.0f;
        case Difficulty::WorldClass: return 575.0f;
    }
    return 490.0f;
}

void Game::update(float dt, const InputState& input) {
    // Clamp dt to avoid tunneling after window drag or stalls
    dt = clampf(dt, 0.0f, 0.05f);
    if (dt <= 0.0f) {
        return;
    }

    updateParticles(dt);

    if (phase_ == MatchPhase::Title ||
        phase_ == MatchPhase::Paused ||
        phase_ == MatchPhase::MatchOver) {
        return;
    }

    updateKeeper(dt, input);

    if (phase_ == MatchPhase::Kickoff) {
        phaseTimer_ -= dt;
        if (phaseTimer_ <= 0.0f) {
            phase_ = MatchPhase::Playing;
            bannerText_.clear();
        }
        return;
    }

    if (phase_ == MatchPhase::GoalScored) {
        phaseTimer_ -= dt;
        if (phaseTimer_ <= 0.0f) {
            if (playerScore_ >= config_.winningScore || enemyScore_ >= config_.winningScore) {
                phase_ = MatchPhase::MatchOver;
                bannerText_ = (playerScore_ > enemyScore_) ? "CLEAN SHEET VICTORY!" : "FULL TIME - DEFEAT";
            } else {
                resetPositions(serveToKeeper_);
                phase_ = MatchPhase::Kickoff;
                phaseTimer_ = 0.65f;
                bannerText_ = "KICK OFF!";
            }
        }
        return;
    }

    // Active play
    updateStrikerAI(dt);
    updateBall(dt);
}

void Game::updateKeeper(float dt, const InputState& input) {
    float moveDir = 0.0f;
    if (input.up) moveDir -= 1.0f;
    if (input.down) moveDir += 1.0f;

    const float baseSpeed = 480.0f;
    const float diveMultiplier = 1.65f;

    bool wantsDive = input.dive && moveDir != 0.0f && keeper_.stamina > 0.08f;
    if (wantsDive) {
        keeper_.diving = true;
        keeper_.stamina = std::max(0.0f, keeper_.stamina - dt * 1.1f);
    } else {
        keeper_.diving = false;
        keeper_.stamina = std::min(1.0f, keeper_.stamina + dt * 0.45f);
    }

    float speed = baseSpeed * (keeper_.diving ? diveMultiplier : 1.0f);
    keeper_.velocityY = moveDir * speed;
    keeper_.y += keeper_.velocityY * dt;
    clampPaddle(keeper_);

    if (keeper_.kickFlash > 0.0f) {
        keeper_.kickFlash = std::max(0.0f, keeper_.kickFlash - dt);
    }
}

void Game::updateStrikerAI(float dt) {
    aiRetargetTimer_ -= dt;
    if (aiRetargetTimer_ <= 0.0f) {
        // Choose a slight aim offset so the striker shoots toward corners rather than dead-center
        float maxOffset = striker_.height * 0.38f;
        aiTargetOffset_ = (randUnit() * 2.0f - 1.0f) * maxOffset;
        aiRetargetTimer_ = (difficulty_ == Difficulty::WorldClass) ? 0.35f : 0.60f;
    }

    float desiredY = config_.pitchHeight * 0.5f;
    if (ball_.vel.x > 0.0f) {
        desiredY = ball_.pos.y + aiTargetOffset_;
    } else {
        // Drift back toward center of goal area while keeper clears
        desiredY = config_.pitchHeight * 0.5f + aiTargetOffset_ * 0.35f;
    }

    float diff = desiredY - striker_.y;
    float deadzone = (difficulty_ == Difficulty::Amateur) ? 14.0f : 6.0f;
    float maxSpeed = strikerSpeedForDifficulty();

    if (std::abs(diff) > deadzone) {
        float dir = (diff > 0.0f) ? 1.0f : -1.0f;
        float step = std::min(std::abs(diff), maxSpeed * dt);
        striker_.velocityY = dir * (step / dt);
        striker_.y += dir * step;
    } else {
        striker_.velocityY = 0.0f;
    }

    clampPaddle(striker_);

    if (striker_.kickFlash > 0.0f) {
        striker_.kickFlash = std::max(0.0f, striker_.kickFlash - dt);
    }
}

void Game::clampPaddle(PlayerEntity& paddle) {
    float halfH = paddle.height * 0.5f;
    float minY = 14.0f + halfH;
    float maxY = config_.pitchHeight - 14.0f - halfH;
    paddle.y = clampf(paddle.y, minY, maxY);
}

void Game::updateBall(float dt) {
    // Substep slightly at very high speeds to guarantee clean collisions
    const int substeps = 2;
    const float subDt = dt / static_cast<float>(substeps);

    for (int s = 0; s < substeps; ++s) {
        ball_.pos.x += ball_.vel.x * subDt;
        ball_.pos.y += ball_.vel.y * subDt;
        ball_.rotation += (ball_.vel.x * 0.012f + ball_.vel.y * 0.008f) * subDt;

        // Top and bottom touchline bounces
        if (ball_.pos.y - ball_.radius <= 10.0f) {
            ball_.pos.y = 10.0f + ball_.radius;
            ball_.vel.y = std::abs(ball_.vel.y);
        } else if (ball_.pos.y + ball_.radius >= config_.pitchHeight - 10.0f) {
            ball_.pos.y = config_.pitchHeight - 10.0f - ball_.radius;
            ball_.vel.y = -std::abs(ball_.vel.y);
        }

        handlePaddleCollision(keeper_, true);
        handlePaddleCollision(striker_, false);

        // Check left endline / player's goal
        if (ball_.pos.x - ball_.radius <= kGoalLineInset) {
            bool inGoalMouth = (ball_.pos.y >= config_.goalTop + 4.0f) &&
                               (ball_.pos.y <= config_.goalBottom - 4.0f);
            if (inGoalMouth) {
                if (ball_.pos.x <= kGoalLineInset) {
                    // Enemy striker scored past the goalkeeper
                    enemyScore_++;
                    currentStreak_ = 0;
                    lastGoalByEnemy_ = true;
                    serveToKeeper_ = true;
                    phase_ = MatchPhase::GoalScored;
                    phaseTimer_ = 1.4f;
                    bannerText_ = "GOAL! ENEMY SCORES!";
                    spawnBurst(ball_.pos, 26, false);
                    return;
                }
            } else {
                // Wide shot hits the endline/post outside the goal mouth -> rebounds into play
                ball_.pos.x = kGoalLineInset + ball_.radius;
                ball_.vel.x = std::abs(ball_.vel.x);
                spawnBurst(ball_.pos, 8, true);
            }
        }

        // Check right endline / enemy's goal
        float rightGoalX = config_.pitchWidth - kGoalLineInset;
        if (ball_.pos.x + ball_.radius >= rightGoalX) {
            bool inGoalMouth = (ball_.pos.y >= config_.goalTop + 4.0f) &&
                               (ball_.pos.y <= config_.goalBottom - 4.0f);
            if (inGoalMouth) {
                if (ball_.pos.x >= rightGoalX) {
                    // Goalkeeper's clearance went all the way into the enemy net!
                    playerScore_++;
                    lastGoalByEnemy_ = false;
                    serveToKeeper_ = false;
                    phase_ = MatchPhase::GoalScored;
                    phaseTimer_ = 1.4f;
                    bannerText_ = "COUNTER GOAL! YOU SCORE!";
                    spawnBurst(ball_.pos, 26, true);
                    return;
                }
            } else {
                // Rebound off right endline outside goal mouth
                ball_.pos.x = rightGoalX - ball_.radius;
                ball_.vel.x = -std::abs(ball_.vel.x);
                spawnBurst(ball_.pos, 8, false);
            }
        }
    }

    if (ball_.powerGlow > 0.0f) {
        ball_.powerGlow = std::max(0.0f, ball_.powerGlow - dt * 1.4f);
    }

    trail_.push_back(ball_.pos);
    if (trail_.size() > 14) {
        trail_.erase(trail_.begin());
    }
}

void Game::handlePaddleCollision(PlayerEntity& paddle, bool isKeeper) {
    // Only collide if ball approaches the paddle face
    if (isKeeper && ball_.vel.x >= 0.0f) return;
    if (!isKeeper && ball_.vel.x <= 0.0f) return;

    float halfW = paddle.width * 0.5f;
    float halfH = paddle.height * 0.5f;

    float closestX = clampf(ball_.pos.x, paddle.x - halfW, paddle.x + halfW);
    float closestY = clampf(ball_.pos.y, paddle.y - halfH, paddle.y + halfH);

    float dx = ball_.pos.x - closestX;
    float dy = ball_.pos.y - closestY;
    float distSq = dx * dx + dy * dy;

    if (distSq > ball_.radius * ball_.radius) {
        return;
    }

    // Push ball outside paddle so it never gets stuck
    if (isKeeper) {
        ball_.pos.x = paddle.x + halfW + ball_.radius + 0.5f;
    } else {
        ball_.pos.x = paddle.x - halfW - ball_.radius - 0.5f;
    }

    float hitOffset = clampf((ball_.pos.y - paddle.y) / halfH, -1.0f, 1.0f);
    float angle = hitOffset * kMaxBounceAngle;

    // Add slight spin from paddle vertical motion
    angle = clampf(angle + (paddle.velocityY / 1800.0f), -kMaxBounceAngle, kMaxBounceAngle);

    rallyHits_++;
    float speedBoost = 18.0f;
    bool powerShot = false;

    if (!isKeeper && (rallyHits_ % 3 == 0)) {
        // Enemy striker occasionally unleashes a faster power shot
        speedBoost = 55.0f;
        powerShot = true;
        ball_.powerGlow = 1.0f;
    }

    ball_.speed = std::min(kMaxBallSpeed, ball_.speed + speedBoost);
    float dirX = isKeeper ? 1.0f : -1.0f;

    ball_.vel.x = dirX * std::cos(angle) * ball_.speed;
    ball_.vel.y = std::sin(angle) * ball_.speed;

    paddle.kickFlash = 0.20f;

    if (isKeeper) {
        saves_++;
        currentStreak_++;
        bestStreak_ = std::max(bestStreak_, currentStreak_);
        spawnBurst({paddle.x + halfW, ball_.pos.y}, 14, true);
    } else {
        spawnBurst({paddle.x - halfW, ball_.pos.y}, powerShot ? 18 : 10, false);
    }
}

void Game::spawnBurst(Vec2 pos, int count, bool isSave) {
    for (int i = 0; i < count; ++i) {
        float angle = randUnit() * 2.0f * kPi;
        float spd = 70.0f + randUnit() * 210.0f;
        Particle p;
        p.pos = pos;
        p.vel = {std::cos(angle) * spd, std::sin(angle) * spd};
        p.maxLife = 0.28f + randUnit() * 0.25f;
        p.life = p.maxLife;
        p.size = 3.0f + randUnit() * 3.5f;
        p.isSave = isSave;
        particles_.push_back(p);
    }
}

void Game::updateParticles(float dt) {
    for (auto& p : particles_) {
        p.pos.x += p.vel.x * dt;
        p.pos.y += p.vel.y * dt;
        p.vel.x *= 0.94f;
        p.vel.y *= 0.94f;
        p.life -= dt;
    }
    particles_.erase(
        std::remove_if(particles_.begin(), particles_.end(),
                       [](const Particle& p) { return p.life <= 0.0f; }),
        particles_.end());
}

void Game::setBallForTest(Vec2 pos, Vec2 vel, float speed) {
    ball_.pos = pos;
    ball_.vel = vel;
    ball_.speed = speed;
}

void Game::setGoalkeeperYForTest(float y) {
    keeper_.y = y;
    clampPaddle(keeper_);
}

void Game::setStrikerYForTest(float y) {
    striker_.y = y;
    clampPaddle(striker_);
}

void Game::setPhaseForTest(MatchPhase phase) {
    phase_ = phase;
}

} // namespace gk
