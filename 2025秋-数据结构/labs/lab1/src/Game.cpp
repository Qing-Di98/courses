#include "../include/Game.h"

Game::Game() = default;

void Game::initGame() {
    gameBoard.reset();
    score = 0;
    moveCount = 0;
    gs=0;

    historyGameBoards = std::stack<GameBoard>();
    startTime = std::chrono::system_clock::now();
    get_score.push(gs);
    historyGameBoards.push(gameBoard);  // Save initial state
}

void Game::updateGame(Direction direction) {
    // Save current state to history
    
    gs = gameBoard.move(direction);
    get_score.push(gs);
    historyGameBoards.push(gameBoard);

    // Get move score and update score
    score += get_score.top();

    //update move count
    moveCount++;

}


void Game::undoLastMove() {
    if (historyGameBoards.size() > 1) {
        // Remove current state
        // TODO 1
        historyGameBoards.pop();       
        // Restore previous state
        // TODO 2
        gameBoard = historyGameBoards.top();
        score -= get_score.top();
        get_score.pop();
        moveCount--;
    } else {
        gameBoard.reset();
    }
}

bool Game::hasWon() const {
    return gameBoard.hasWinningTile();
}

bool Game::hasLost() const {
    return gameBoard.isGameOver();
}

double Game::getElapsedTime() const {
    auto endTime = std::chrono::system_clock::now();
    std::chrono::duration<double> elapsedSeconds = endTime - startTime;
    return elapsedSeconds.count();
}

int Game::getScore() const {
    return score;
}

int Game::getMoveCount() const {
    return moveCount;
}

const GameBoard& Game::getGameBoard() const {
    return gameBoard;
}