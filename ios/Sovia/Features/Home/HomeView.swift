import SwiftUI

struct HomeView: View {
    @State private var showAllLenses = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                greeting
                hero
                promptList
                lenses
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .navigationTitle("Sovia")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: { showAllLenses.toggle() }) {
                    Label("Browse lenses", systemImage: "magnifyingglass")
                }
            }
        }
    }

    private var greeting: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Good morning.")
                .font(.title3.weight(.semibold))
            Text("What would you like to explore today?")
                .foregroundStyle(.secondary)
        }
    }

    private var hero: some View {
        NavigationLink(value: ReflectionLens.samples[0]) {
            ZStack(alignment: .bottomLeading) {
                MountainArtwork(palette: 0)
                    .frame(height: 176)
                LinearGradient(colors: [.clear, .black.opacity(0.62)], startPoint: .center, endPoint: .bottom)
                Text("A clearer you\nstarts with a\nbraver question.")
                    .font(.title3.weight(.medium))
                    .foregroundStyle(.white)
                    .padding(18)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .navigationDestination(for: ReflectionLens.self) { lens in
            SessionView(lens: lens)
        }
    }

    private var promptList: some View {
        VStack(spacing: 0) {
            ForEach(ExplorationPrompt.samples) { prompt in
                NavigationLink {
                    SessionView(lens: .samples[0], startingPrompt: prompt.title)
                } label: {
                    HStack(spacing: 13) {
                        Image(systemName: prompt.icon)
                            .frame(width: 20)
                        Text(prompt.title)
                            .font(.subheadline)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 14)
                    .frame(height: 48)
                }
                if prompt.id != ExplorationPrompt.samples.last?.id {
                    Divider().padding(.leading, 47)
                }
            }
        }
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private var lenses: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Explore different lenses").font(.headline)
                Spacer()
                Button(showAllLenses ? "Show less" : "See all") {
                    withAnimation { showAllLenses.toggle() }
                }
                .font(.caption)
            }
            ForEach(showAllLenses ? ReflectionLens.samples : Array(ReflectionLens.samples.prefix(3))) { lens in
                NavigationLink(value: lens) {
                    HStack(spacing: 12) {
                        MountainArtwork(palette: lens.artwork)
                            .frame(width: 76, height: 50)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(lens.title).font(.subheadline.weight(.medium))
                            Text(lens.subtitle).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .foregroundStyle(.primary)
                }
            }
        }
    }
}

#Preview {
    NavigationStack { HomeView() }
}
