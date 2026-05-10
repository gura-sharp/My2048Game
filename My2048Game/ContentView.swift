//
//  ContentView.swift
//  My2048Game
//
//  Created by Apple on 2026/05/08.
//

import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = GameViewModel()

    var body: some View {
        GameScreen(viewModel: viewModel)
    }
}

#Preview {
    ContentView()
}
