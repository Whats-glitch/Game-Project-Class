#import <Cocoa/Cocoa.h>
#include <chrono>
#include <cmath>
#include <cstdlib>
#include <ctime>
#include <string>

#include "game.hpp"

namespace {

constexpr CGFloat kHudHeight = 72.0;

NSColor* ColorFromRGB(CGFloat r, CGFloat g, CGFloat b, CGFloat a = 1.0) {
    return [NSColor colorWithCalibratedRed:r / 255.0 green:g / 255.0 blue:b / 255.0 alpha:a];
}

void DrawCenteredText(NSString* text, NSRect rect, NSFont* font, NSColor* color) {
    NSMutableParagraphStyle* style = [[NSMutableParagraphStyle alloc] init];
    style.alignment = NSTextAlignmentCenter;

    NSDictionary* attrs = @{
        NSFontAttributeName: font,
        NSForegroundColorAttributeName: color,
        NSParagraphStyleAttributeName: style
    };

    NSSize size = [text sizeWithAttributes:attrs];
    NSRect drawRect = NSMakeRect(
        rect.origin.x,
        rect.origin.y + (rect.size.height - size.height) * 0.5,
        rect.size.width,
        size.height
    );
    [text drawInRect:drawRect withAttributes:attrs];
}

void DrawTextAt(NSString* text, NSPoint point, NSFont* font, NSColor* color, NSTextAlignment align, CGFloat width) {
    NSMutableParagraphStyle* style = [[NSMutableParagraphStyle alloc] init];
    style.alignment = align;

    NSDictionary* attrs = @{
        NSFontAttributeName: font,
        NSForegroundColorAttributeName: color,
        NSParagraphStyleAttributeName: style
    };
    [text drawInRect:NSMakeRect(point.x, point.y, width, 32.0) withAttributes:attrs];
}

} // namespace

@interface PitchView : NSView {
    gk::Game _game;
    gk::InputState _input;
    NSTimer* _timer;
    std::chrono::steady_clock::time_point _lastTick;
}
@end

@implementation PitchView

- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        _lastTick = std::chrono::steady_clock::now();
        _timer = [NSTimer scheduledTimerWithTimeInterval:(1.0 / 60.0)
                                                  target:self
                                                selector:@selector(onTick:)
                                                userInfo:nil
                                                 repeats:YES];
        [[NSRunLoop currentRunLoop] addTimer:_timer forMode:NSRunLoopCommonModes];
    }
    return self;
}

- (void)dealloc {
    [_timer invalidate];
}

- (BOOL)isFlipped {
    return YES;
}

- (BOOL)acceptsFirstResponder {
    return YES;
}

- (void)onTick:(NSTimer*)timer {
    (void)timer;
    auto now = std::chrono::steady_clock::now();
    float dt = std::chrono::duration<float>(now - _lastTick).count();
    _lastTick = now;

    _game.update(dt, _input);
    [self setNeedsDisplay:YES];
}

- (void)keyDown:(NSEvent*)event {
    unsigned short code = event.keyCode;
    if (code == 126 || code == 13) { // Up arrow or W
        _input.up = true;
    } else if (code == 125 || code == 1) { // Down arrow or S
        _input.down = true;
    } else if (!event.isARepeat) {
        if (code == 49 || code == 36) { // Space or Return
            _game.triggerAction();
        } else if (code == 35) { // P
            _game.togglePause();
        } else if (code == 15) { // R
            _game.startNewMatch();
        } else if (code == 18) { // 1
            _game.setDifficulty(gk::Difficulty::Amateur);
        } else if (code == 19) { // 2
            _game.setDifficulty(gk::Difficulty::Pro);
        } else if (code == 20) { // 3
            _game.setDifficulty(gk::Difficulty::WorldClass);
        } else if (code == 53) { // Esc
            [NSApp terminate:nil];
        }
    }
}

- (void)keyUp:(NSEvent*)event {
    unsigned short code = event.keyCode;
    if (code == 126 || code == 13) {
        _input.up = false;
    } else if (code == 125 || code == 1) {
        _input.down = false;
    }
}

- (void)flagsChanged:(NSEvent*)event {
    _input.dive = (event.modifierFlags & NSEventModifierFlagShift) != 0;
}

- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    const auto& cfg = _game.config();

    [self drawHUD:cfg];

    NSGraphicsContext* ctx = [NSGraphicsContext currentContext];
    [ctx saveGraphicsState];
    NSAffineTransform* xform = [NSAffineTransform transform];
    [xform translateXBy:0.0 yBy:kHudHeight];
    [xform concat];

    [self drawPitch:cfg];
    [self drawGoals:cfg];
    [self drawParticles];
    [self drawTrail];
    [self drawGoalkeeper];
    [self drawStriker];
    [self drawBall];
    [self drawOverlay:cfg];

    [ctx restoreGraphicsState];
}

- (void)drawHUD:(const gk::GameConfig&)cfg {
    NSRect hudRect = NSMakeRect(0, 0, cfg.pitchWidth, kHudHeight);
    [ColorFromRGB(18, 24, 33) setFill];
    NSRectFill(hudRect);

    // Bottom divider
    [ColorFromRGB(46, 58, 74) setFill];
    NSRectFill(NSMakeRect(0, kHudHeight - 2, cfg.pitchWidth, 2));

    NSFont* labelFont = [NSFont systemFontOfSize:11 weight:NSFontWeightBold];
    NSFont* scoreFont = [NSFont monospacedDigitSystemFontOfSize:30 weight:NSFontWeightHeavy];
    NSFont* statFont = [NSFont monospacedDigitSystemFontOfSize:13 weight:NSFontWeightBold];

    // Left: Goalkeeper (Player)
    [ColorFromRGB(250, 204, 21) setFill];
    NSRectFill(NSMakeRect(20, 14, 6, 44));
    DrawTextAt(@"GOALKEEPER (YOU)", NSMakePoint(34, 14), labelFont, ColorFromRGB(250, 204, 21), NSTextAlignmentLeft, 180);
    NSString* pScoreStr = [NSString stringWithFormat:@"%d", _game.playerScore()];
    DrawTextAt(pScoreStr, NSMakePoint(180, 15), scoreFont, [NSColor whiteColor], NSTextAlignmentRight, 48);

    // Stamina bar under player label
    NSRect stamBg = NSMakeRect(34, 36, 110, 8);
    [ColorFromRGB(40, 50, 65) setFill];
    [[NSBezierPath bezierPathWithRoundedRect:stamBg xRadius:4 yRadius:4] fill];
    CGFloat stamW = 110.0 * _game.goalkeeper().stamina;
    [(_game.goalkeeper().diving ? ColorFromRGB(56, 189, 248) : ColorFromRGB(250, 204, 21)) setFill];
    [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(34, 36, stamW, 8) xRadius:4 yRadius:4] fill];
    DrawTextAt(@"DIVE STAMINA (SHIFT)", NSMakePoint(34, 48), [NSFont systemFontOfSize:9 weight:NSFontWeightMedium], ColorFromRGB(148, 163, 184), NSTextAlignmentLeft, 140);

    // Center: Match info & Saves
    NSString* diffName = @"PRO";
    if (_game.difficulty() == gk::Difficulty::Amateur) diffName = @"AMATEUR";
    else if (_game.difficulty() == gk::Difficulty::WorldClass) diffName = @"WORLD CLASS";

    NSString* centerTop = [NSString stringWithFormat:@"FIRST TO %d GOALS  •  %@", cfg.winningScore, diffName];
    DrawCenteredText(centerTop, NSMakeRect(270, 10, 420, 20), labelFont, ColorFromRGB(148, 163, 184));

    NSString* centerStats = [NSString stringWithFormat:@"SAVES: %d    STREAK: %d (BEST %d)",
                             _game.saves(), _game.currentStreak(), _game.bestStreak()];
    DrawCenteredText(centerStats, NSMakeRect(270, 34, 420, 24), statFont, ColorFromRGB(226, 232, 240));

    // Right: Enemy Striker (CPU)
    NSString* eScoreStr = [NSString stringWithFormat:@"%d", _game.enemyScore()];
    DrawTextAt(eScoreStr, NSMakePoint(cfg.pitchWidth - 228, 15), scoreFont, [NSColor whiteColor], NSTextAlignmentLeft, 48);
    DrawTextAt(@"ENEMY STRIKER (CPU)", NSMakePoint(cfg.pitchWidth - 214, 14), labelFont, ColorFromRGB(248, 113, 113), NSTextAlignmentRight, 180);
    DrawTextAt(@"1: AMATEUR  2: PRO  3: WORLD", NSMakePoint(cfg.pitchWidth - 234, 48), [NSFont systemFontOfSize:9 weight:NSFontWeightMedium], ColorFromRGB(148, 163, 184), NSTextAlignmentRight, 200);
    [ColorFromRGB(239, 68, 68) setFill];
    NSRectFill(NSMakeRect(cfg.pitchWidth - 26, 14, 6, 44));
}

- (void)drawPitch:(const gk::GameConfig&)cfg {
    // Alternating mown grass bands
    const int stripes = 12;
    CGFloat stripeW = cfg.pitchWidth / stripes;
    for (int i = 0; i < stripes; ++i) {
        NSColor* c = (i % 2 == 0) ? ColorFromRGB(35, 112, 52) : ColorFromRGB(42, 128, 60);
        [c setFill];
        NSRectFill(NSMakeRect(i * stripeW, 0, stripeW + 1, cfg.pitchHeight));
    }

    NSColor* lineColor = ColorFromRGB(255, 255, 255, 0.78);
    [lineColor setStroke];

    // Outer pitch boundary
    NSBezierPath* border = [NSBezierPath bezierPathWithRect:NSMakeRect(18, 10, cfg.pitchWidth - 36, cfg.pitchHeight - 20)];
    border.lineWidth = 2.5;
    [border stroke];

    // Halfway line
    NSBezierPath* halfLine = [NSBezierPath bezierPath];
    [halfLine moveToPoint:NSMakePoint(cfg.pitchWidth * 0.5, 10)];
    [halfLine lineToPoint:NSMakePoint(cfg.pitchWidth * 0.5, cfg.pitchHeight - 10)];
    halfLine.lineWidth = 2.0;
    [halfLine stroke];

    // Center circle and spot
    CGFloat cx = cfg.pitchWidth * 0.5;
    CGFloat cy = cfg.pitchHeight * 0.5;
    NSBezierPath* centerCircle = [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(cx - 74, cy - 74, 148, 148)];
    centerCircle.lineWidth = 2.0;
    [centerCircle stroke];

    [lineColor setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(cx - 4, cy - 4, 8, 8)] fill];

    // Left penalty area & 6-yard box
    CGFloat penW = 148, penH = 340;
    NSBezierPath* leftPen = [NSBezierPath bezierPathWithRect:NSMakeRect(18, cy - penH * 0.5, penW, penH)];
    leftPen.lineWidth = 2.0;
    [leftPen stroke];

    NSBezierPath* leftSix = [NSBezierPath bezierPathWithRect:NSMakeRect(18, cy - 110, 56, 220)];
    leftSix.lineWidth = 2.0;
    [leftSix stroke];

    // Right penalty area & 6-yard box
    NSBezierPath* rightPen = [NSBezierPath bezierPathWithRect:NSMakeRect(cfg.pitchWidth - 18 - penW, cy - penH * 0.5, penW, penH)];
    rightPen.lineWidth = 2.0;
    [rightPen stroke];

    NSBezierPath* rightSix = [NSBezierPath bezierPathWithRect:NSMakeRect(cfg.pitchWidth - 18 - 56, cy - 110, 56, 220)];
    rightSix.lineWidth = 2.0;
    [rightSix stroke];
}

- (void)drawGoals:(const gk::GameConfig&)cfg {
    CGFloat goalH = cfg.goalBottom - cfg.goalTop;

    auto drawNet = [&](CGFloat x, CGFloat w, NSColor* tint) {
        [tint setFill];
        NSRectFill(NSMakeRect(x, cfg.goalTop, w, goalH));

        [ColorFromRGB(255, 255, 255, 0.35) setStroke];
        NSBezierPath* mesh = [NSBezierPath bezierPath];
        for (CGFloat y = cfg.goalTop; y <= cfg.goalBottom; y += 16.0) {
            [mesh moveToPoint:NSMakePoint(x, y)];
            [mesh lineToPoint:NSMakePoint(x + w, y)];
        }
        for (CGFloat gx = x; gx <= x + w; gx += 6.0) {
            [mesh moveToPoint:NSMakePoint(gx, cfg.goalTop)];
            [mesh lineToPoint:NSMakePoint(gx, cfg.goalBottom)];
        }
        mesh.lineWidth = 1.0;
        [mesh stroke];
    };

    // Left goal (Player's goal)
    drawNet(2, 16, ColorFromRGB(250, 204, 21, 0.16));
    // Right goal (Enemy's goal)
    drawNet(cfg.pitchWidth - 18, 16, ColorFromRGB(239, 68, 68, 0.16));

    // Goalposts
    [[NSColor whiteColor] setFill];
    auto drawPost = [](CGFloat x, CGFloat y) {
        [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(x - 5, y - 5, 10, 10)] fill];
    };
    drawPost(18, cfg.goalTop);
    drawPost(18, cfg.goalBottom);
    drawPost(cfg.pitchWidth - 18, cfg.goalTop);
    drawPost(cfg.pitchWidth - 18, cfg.goalBottom);
}

- (void)drawGoalkeeper {
    const auto& gk = _game.goalkeeper();
    NSRect body = NSMakeRect(gk.x - gk.width * 0.5, gk.y - gk.height * 0.5, gk.width, gk.height);

    // Subtle shadow
    [ColorFromRGB(0, 0, 0, 0.25) setFill];
    [[NSBezierPath bezierPathWithRoundedRect:NSOffsetRect(body, 3, 4) xRadius:8 yRadius:8] fill];

    // Dive / save aura
    if (gk.diving || gk.kickFlash > 0.0f) {
        [ColorFromRGB(56, 189, 248, 0.45) setStroke];
        NSBezierPath* aura = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(body, -4, -4) xRadius:10 yRadius:10];
        aura.lineWidth = 3.0;
        [aura stroke];
    }

    // Keeper jersey (bright gold/yellow)
    NSColor* jersey = gk.kickFlash > 0.0f ? ColorFromRGB(254, 240, 138) : ColorFromRGB(250, 204, 21);
    [jersey setFill];
    [[NSBezierPath bezierPathWithRoundedRect:body xRadius:7 yRadius:7] fill];

    // Dark collar/stripe detail
    [ColorFromRGB(15, 23, 42) setFill];
    NSRectFill(NSMakeRect(gk.x - 4, gk.y - gk.height * 0.35, 8, gk.height * 0.70));

    // White goalkeeper gloves at top and bottom reach edges facing the pitch
    [[NSColor whiteColor] setFill];
    CGFloat gloveX = gk.x + gk.width * 0.5 - 3;
    [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(gloveX, gk.y - gk.height * 0.5 + 4, 8, 18) xRadius:3 yRadius:3] fill];
    [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(gloveX, gk.y + gk.height * 0.5 - 22, 8, 18) xRadius:3 yRadius:3] fill];

    // Head/cap marker at center
    [ColorFromRGB(15, 23, 42) setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(gk.x - 7, gk.y - 7, 14, 14)] fill];
}

- (void)drawStriker {
    const auto& st = _game.striker();
    NSRect body = NSMakeRect(st.x - st.width * 0.5, st.y - st.height * 0.5, st.width, st.height);

    // Shadow
    [ColorFromRGB(0, 0, 0, 0.25) setFill];
    [[NSBezierPath bezierPathWithRoundedRect:NSOffsetRect(body, 3, 4) xRadius:8 yRadius:8] fill];

    if (st.kickFlash > 0.0f) {
        [ColorFromRGB(251, 146, 60, 0.55) setStroke];
        NSBezierPath* aura = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(body, -4, -4) xRadius:10 yRadius:10];
        aura.lineWidth = 3.0;
        [aura stroke];
    }

    // Enemy crimson kit
    NSColor* kit = st.kickFlash > 0.0f ? ColorFromRGB(252, 165, 165) : ColorFromRGB(220, 38, 38);
    [kit setFill];
    [[NSBezierPath bezierPathWithRoundedRect:body xRadius:7 yRadius:7] fill];

    // White team stripe
    [[NSColor whiteColor] setFill];
    NSRectFill(NSMakeRect(st.x - 3, st.y - st.height * 0.35, 6, st.height * 0.70));

    // Striker boots facing left
    [ColorFromRGB(17, 24, 39) setFill];
    CGFloat bootX = st.x - st.width * 0.5 - 5;
    [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(bootX, st.y - 16, 8, 12) xRadius:3 yRadius:3] fill];
    [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(bootX, st.y + 4, 8, 12) xRadius:3 yRadius:3] fill];
}

- (void)drawTrail {
    const auto& trail = _game.trail();
    const auto& ball = _game.ball();
    if (trail.empty()) return;

    for (size_t i = 0; i < trail.size(); ++i) {
        CGFloat frac = static_cast<CGFloat>(i + 1) / static_cast<CGFloat>(trail.size());
        CGFloat r = ball.radius * (0.35 + 0.55 * frac);
        NSColor* c = (ball.powerGlow > 0.1f)
            ? ColorFromRGB(251, 146, 60, 0.40 * frac)
            : ColorFromRGB(255, 255, 255, 0.22 * frac);
        [c setFill];
        [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(trail[i].x - r, trail[i].y - r, r * 2, r * 2)] fill];
    }
}

- (void)drawBall {
    const auto& b = _game.ball();

    // Power shot glow
    if (b.powerGlow > 0.05f) {
        [ColorFromRGB(249, 115, 22, 0.45 * b.powerGlow) setFill];
        CGFloat gr = b.radius + 7.0;
        [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(b.pos.x - gr, b.pos.y - gr, gr * 2, gr * 2)] fill];
    }

    // Shadow
    [ColorFromRGB(0, 0, 0, 0.28) setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(b.pos.x - b.radius + 3, b.pos.y - b.radius + 4, b.radius * 2, b.radius * 2)] fill];

    // White leather ball
    [[NSColor whiteColor] setFill];
    NSRect ballRect = NSMakeRect(b.pos.x - b.radius, b.pos.y - b.radius, b.radius * 2, b.radius * 2);
    [[NSBezierPath bezierPathWithOvalInRect:ballRect] fill];

    // Rotating pentagon patches
    [ColorFromRGB(24, 24, 27) setFill];
    CGFloat pr = 3.2;
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(b.pos.x - pr, b.pos.y - pr, pr * 2, pr * 2)] fill];
    for (int k = 0; k < 3; ++k) {
        CGFloat a = b.rotation + k * (2.0 * M_PI / 3.0);
        CGFloat px = b.pos.x + std::cos(a) * (b.radius * 0.62);
        CGFloat py = b.pos.y + std::sin(a) * (b.radius * 0.62);
        [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(px - 2.3, py - 2.3, 4.6, 4.6)] fill];
    }

    [ColorFromRGB(30, 41, 59) setStroke];
    NSBezierPath* rim = [NSBezierPath bezierPathWithOvalInRect:ballRect];
    rim.lineWidth = 1.4;
    [rim stroke];
}

- (void)drawParticles {
    for (const auto& p : _game.particles()) {
        CGFloat alpha = std::max(0.0f, p.life / p.maxLife);
        NSColor* c = p.isSave
            ? ColorFromRGB(250, 204, 21, alpha)
            : ColorFromRGB(248, 113, 113, alpha);
        [c setFill];
        [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(p.pos.x - p.size * 0.5, p.pos.y - p.size * 0.5, p.size, p.size)] fill];
    }
}

- (void)drawOverlay:(const gk::GameConfig&)cfg {
    auto phase = _game.phase();
    if (phase == gk::MatchPhase::Playing) {
        return;
    }

    if (phase == gk::MatchPhase::Title || phase == gk::MatchPhase::Paused || phase == gk::MatchPhase::MatchOver) {
        NSRect card = NSMakeRect(cfg.pitchWidth * 0.5 - 245, cfg.pitchHeight * 0.5 - 105, 490, 210);
        [ColorFromRGB(15, 23, 42, 0.88) setFill];
        [[NSBezierPath bezierPathWithRoundedRect:card xRadius:16 yRadius:16] fill];

        [ColorFromRGB(250, 204, 21, 0.75) setStroke];
        NSBezierPath* border = [NSBezierPath bezierPathWithRoundedRect:card xRadius:16 yRadius:16];
        border.lineWidth = 2.0;
        [border stroke];

        NSString* title = @"GOALKEEPER PONG";
        NSString* sub = @"Defend your net against the Enemy Striker!";
        NSString* prompt = [NSString stringWithUTF8String:_game.bannerText().c_str()];

        if (phase == gk::MatchPhase::MatchOver) {
            title = prompt;
            sub = [NSString stringWithFormat:@"Final: YOU %d - %d ENEMY   •   Saves: %d   •   Best Streak: %d",
                   _game.playerScore(), _game.enemyScore(), _game.saves(), _game.bestStreak()];
            prompt = @"PRESS SPACE OR R TO PLAY AGAIN";
        } else if (phase == gk::MatchPhase::Paused) {
            title = @"MATCH PAUSED";
            sub = @"Catch your breath, keeper.";
            prompt = @"PRESS SPACE OR P TO RESUME";
        }

        DrawCenteredText(title, NSMakeRect(card.origin.x, card.origin.y + 24, card.size.width, 36),
                         [NSFont systemFontOfSize:26 weight:NSFontWeightHeavy], ColorFromRGB(250, 204, 21));
        DrawCenteredText(sub, NSMakeRect(card.origin.x + 16, card.origin.y + 68, card.size.width - 32, 26),
                         [NSFont systemFontOfSize:14 weight:NSFontWeightMedium], [NSColor whiteColor]);
        DrawCenteredText(prompt, NSMakeRect(card.origin.x, card.origin.y + 108, card.size.width, 28),
                         [NSFont systemFontOfSize:15 weight:NSFontWeightBold], ColorFromRGB(56, 189, 248));
        DrawCenteredText(@"W/S or ↑/↓: Move   •   Shift: Dive Boost   •   1/2/3: Difficulty   •   Esc: Quit",
                         NSMakeRect(card.origin.x + 12, card.origin.y + 152, card.size.width - 24, 24),
                         [NSFont systemFontOfSize:11 weight:NSFontWeightRegular], ColorFromRGB(148, 163, 184));
    } else if (!_game.bannerText().empty()) {
        // Kickoff or Goal banner
        NSRect pill = NSMakeRect(cfg.pitchWidth * 0.5 - 210, cfg.pitchHeight * 0.5 - 30, 420, 60);
        NSColor* bg = _game.lastGoalByEnemy() && phase == gk::MatchPhase::GoalScored
            ? ColorFromRGB(153, 27, 27, 0.90)
            : ColorFromRGB(15, 23, 42, 0.88);
        [bg setFill];
        [[NSBezierPath bezierPathWithRoundedRect:pill xRadius:12 yRadius:12] fill];

        NSString* banner = [NSString stringWithUTF8String:_game.bannerText().c_str()];
        DrawCenteredText(banner, pill, [NSFont systemFontOfSize:22 weight:NSFontWeightHeavy], [NSColor whiteColor]);
    }
}

@end

int main(int argc, const char* argv[]) {
    (void)argc;
    (void)argv;
    std::srand(static_cast<unsigned int>(std::time(nullptr)));

    @autoreleasepool {
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];

        gk::GameConfig cfg;
        NSRect frame = NSMakeRect(0, 0, cfg.pitchWidth, cfg.pitchHeight + kHudHeight);
        NSWindowStyleMask style = NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable;

        NSWindow* window = [[NSWindow alloc] initWithContentRect:frame
                                                       styleMask:style
                                                         backing:NSBackingStoreBuffered
                                                           defer:NO];
        [window setTitle:@"Goalkeeper Pong"];
        [window center];

        PitchView* view = [[PitchView alloc] initWithFrame:frame];
        [window setContentView:view];
        [window makeFirstResponder:view];
        [window makeKeyAndOrderFront:nil];

        // Quit cleanly when window is closed
        [[NSNotificationCenter defaultCenter]
            addObserverForName:NSWindowWillCloseNotification
                        object:window
                         queue:nil
                    usingBlock:^(NSNotification* note) {
                        (void)note;
                        [NSApp terminate:nil];
                    }];

        [NSApp activateIgnoringOtherApps:YES];
        [NSApp run];
    }
    return 0;
}
