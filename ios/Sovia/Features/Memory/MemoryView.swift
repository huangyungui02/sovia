import SwiftData
import SwiftUI

struct MemoryView: View {
    @Query(sort: \MemoryEntry.date, order: .reverse) private var entries: [MemoryEntry]
    @State private var category = "Insights"
    @State private var showSearch = false
    private let categories = ["Insights", "Decisions", "Turning Points"]

    private var filtered: [MemoryEntry] { entries.filter { $0.category == category } }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                filters.padding(.bottom, 18)
                if filtered.isEmpty {
                    ContentUnavailableView("No memories yet", systemImage: "book.closed", description: Text("Reflections in this category will appear here."))
                        .padding(.top, 80)
                } else {
                    ForEach(filtered) { entry in MemoryTimelineRow(entry: entry) }
                }
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 24)
        }
        .navigationTitle("Memory")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: { showSearch = true }) {
                    Label("Search memory", systemImage: "magnifyingglass")
                }
            }
        }
        .sheet(isPresented: $showSearch) { MemorySearchView(entries: entries) }
    }

    private var filters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(categories, id: \.self) { value in
                    Button { withAnimation { category = value } } label: {
                        Text(value)
                            .font(.caption)
                            .foregroundStyle(category == value ? Color.white : .primary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(category == value ? Color.black : Color(.secondarySystemFill), in: Capsule())
                    }
                        .buttonStyle(.plain)
                }
            }
        }
    }
}

private struct MemoryTimelineRow: View {
    let entry: MemoryEntry

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                Circle().fill(.black).frame(width: 8, height: 8)
                Rectangle().fill(Color(.separator)).frame(width: 1).frame(minHeight: 148)
            }
            VStack(alignment: .leading, spacing: 10) {
                Text(entry.date.formatted(date: .abbreviated, time: .omitted))
                    .font(.caption).foregroundStyle(.secondary)
                HStack(alignment: .top, spacing: 12) {
                    MountainArtwork(palette: entry.artwork)
                        .frame(width: 76, height: 92)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    VStack(alignment: .leading, spacing: 6) {
                        Text(entry.title).font(.subheadline.weight(.semibold))
                        Text(entry.detail).font(.caption).foregroundStyle(.secondary).lineLimit(4)
                    }
                }
            }
            .padding(.bottom, 20)
        }
    }
}

private struct MemorySearchView: View {
    @Environment(\.dismiss) private var dismiss
    let entries: [MemoryEntry]
    @State private var query = ""

    private var results: [MemoryEntry] {
        guard !query.isEmpty else { return entries }
        return entries.filter { $0.title.localizedCaseInsensitiveContains(query) || $0.detail.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        NavigationStack {
            List(results) { entry in
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.title).font(.headline)
                    Text(entry.detail).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                }
            }
            .searchable(text: $query, prompt: "Search your reflections")
            .navigationTitle("Search Memory")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}
