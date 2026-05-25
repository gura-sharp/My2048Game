//
//  ContentView.swift
//  My2048Game
//
//  Created by Apple on 2026/05/08.
//

import SwiftUI

struct ContentView: View {
    @StateObject private var gameCenterService: GameCenterBattleService
    @StateObject private var viewModel: GameViewModel

    init() {
        let gameCenterService = GameCenterBattleService()
        _gameCenterService = StateObject(wrappedValue: gameCenterService)
        _viewModel = StateObject(wrappedValue: GameViewModel(gameCenterService: gameCenterService))
    }

    var body: some View {
        GameScreen(viewModel: viewModel, gameCenterService: gameCenterService)
    }
}

#Preview {
    ContentView()
}
