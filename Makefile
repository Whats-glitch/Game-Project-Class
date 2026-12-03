CXX := clang++
CXXFLAGS := -std=c++17 -Wall -Wextra -Werror -O2
FRAMEWORKS := -framework Cocoa -framework CoreGraphics

TARGET := goalkeeper_pong
TEST_BIN := test_game

.PHONY: all run test clean

all: $(TARGET)

$(TARGET): src/main.mm src/game.cpp src/game.hpp
	$(CXX) $(CXXFLAGS) -fobjc-arc src/main.mm src/game.cpp -o $(TARGET) $(FRAMEWORKS)

$(TEST_BIN): tests/test_game.cpp src/game.cpp src/game.hpp
	$(CXX) $(CXXFLAGS) tests/test_game.cpp src/game.cpp -o $(TEST_BIN)

test: $(TEST_BIN)
	./$(TEST_BIN)

run: $(TARGET)
	./$(TARGET)

clean:
	rm -f $(TARGET) $(TEST_BIN)
