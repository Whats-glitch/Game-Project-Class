CXX := clang++
CXXFLAGS := -std=c++17 -Wall -Wextra -Werror -O2
FRAMEWORKS := -framework Cocoa -framework CoreGraphics

TARGET := goalkeeper_pong
TEST_BIN := test_game

.PHONY: all run test web clean

all: $(TARGET)

$(TARGET): src/main.mm src/game.cpp src/game.hpp
	$(CXX) $(CXXFLAGS) -fobjc-arc src/main.mm src/game.cpp -o $(TARGET) $(FRAMEWORKS)

$(TEST_BIN): tests/test_game.cpp src/game.cpp src/game.hpp src/web_bridge.cpp src/web_bridge.hpp
	$(CXX) $(CXXFLAGS) tests/test_game.cpp src/game.cpp src/web_bridge.cpp -o $(TEST_BIN)

test: $(TEST_BIN)
	./$(TEST_BIN)

run: $(TARGET)
	./$(TARGET)

web: src/web_bridge.cpp src/web_bridge.hpp src/game.cpp src/game.hpp
	emcc src/web_bridge.cpp src/game.cpp $(CXXFLAGS) \
		-s WASM=1 -s MODULARIZE=1 -s EXPORT_NAME="createGoalkeeperModule" \
		-s EXPORTED_RUNTIME_METHODS='["UTF8ToString"]' \
		-o web/goalkeeper_pong.js

clean:
	rm -f $(TARGET) $(TEST_BIN) web/goalkeeper_pong.js web/goalkeeper_pong.wasm
