#pragma once

#include <string>
#include <vector>

namespace gk {

enum class Difficulty {
    Amateur = 1,
    Pro = 2,
    WorldClass = 3
};

enum class MatchPhase {
    Title,
    Kickoff,
    Playing,
    GoalScored,
    Paused,
    MatchOver
};

struct Vec2 {
    float x = 0.0f;
    float y = 0.0f;
};

struct InputState {
    bool up = false;
    bool down = false;
    bool dive = false;
};

struct PlayerEntity {
    float x = 0.0f;
    float y = 0.0f;
    float width = 22.0f;
    float height = 110.0f;
    float velocityY = 0.0f;
    float stamina = 1.0f;       // 0.0 .. 1.0 for quick dive/sprint
    bool diving = false;
    float kickFlash = 0.0f;     // visual flash timer on hit
};

struct Ball {
    Vec2 pos;
    Vec2 vel;
    float radius = 11.0f;
    float speed = 460.0f;
    float rotation = 0.0f;
    float powerGlow = 0.0f;     // highlights fast striker shots
};

struct Particle {
    Vec2 pos;
    Vec2 vel;
    float life = 0.0f;
    float maxLife = 0.5f;
    float size = 4.0f;
    bool isSave = false;
};

struct GameConfig {
    float pitchWidth = 960.0f;
    float pitchHeight = 600.0f;
    float goalTop = 155.0f;
    float goalBottom = 445.0f;
    float keeperX = 56.0f;
    float strikerX = 882.0f;
    int winningScore = 5;
};

class Game {
public:
    explicit Game(const GameConfig& config = GameConfig{});

    void startNewMatch();
    void togglePause();
    void setDifficulty(Difficulty diff);
    void triggerAction(); // Space/Enter: start, resume, or restart

    void update(float dt, const InputState& input);

    const GameConfig& config() const { return config_; }
    MatchPhase phase() const { return phase_; }
    Difficulty difficulty() const { return difficulty_; }

    const PlayerEntity& goalkeeper() const { return keeper_; }
    const PlayerEntity& striker() const { return striker_; }
    const Ball& ball() const { return ball_; }
    const std::vector<Vec2>& trail() const { return trail_; }
    const std::vector<Particle>& particles() const { return particles_; }

    int playerScore() const { return playerScore_; }
    int enemyScore() const { return enemyScore_; }
    int saves() const { return saves_; }
    int bestStreak() const { return bestStreak_; }
    int currentStreak() const { return currentStreak_; }
    int rallyHits() const { return rallyHits_; }
    const std::string& bannerText() const { return bannerText_; }
    bool lastGoalByEnemy() const { return lastGoalByEnemy_; }

    // Helpers exposed for testing/inspection
    void setBallForTest(Vec2 pos, Vec2 vel, float speed);
    void setGoalkeeperYForTest(float y);
    void setStrikerYForTest(float y);
    void setPhaseForTest(MatchPhase phase);

private:
    void resetPositions(bool serveTowardKeeper);
    void updateKeeper(float dt, const InputState& input);
    void updateStrikerAI(float dt);
    void updateBall(float dt);
    void updateParticles(float dt);
    void handlePaddleCollision(PlayerEntity& paddle, bool isKeeper);
    void spawnBurst(Vec2 pos, int count, bool isSave);
    void clampPaddle(PlayerEntity& paddle);
    float strikerSpeedForDifficulty() const;
    float baseBallSpeedForDifficulty() const;

    GameConfig config_;
    MatchPhase phase_ = MatchPhase::Title;
    Difficulty difficulty_ = Difficulty::Pro;

    PlayerEntity keeper_;
    PlayerEntity striker_;
    Ball ball_;

    std::vector<Vec2> trail_;
    std::vector<Particle> particles_;

    int playerScore_ = 0;
    int enemyScore_ = 0;
    int saves_ = 0;
    int currentStreak_ = 0;
    int bestStreak_ = 0;
    int rallyHits_ = 0;

    float phaseTimer_ = 0.0f;
    float aiTargetOffset_ = 0.0f;
    float aiRetargetTimer_ = 0.0f;
    bool serveToKeeper_ = true;
    bool lastGoalByEnemy_ = false;
    std::string bannerText_;
};

} // namespace gk
