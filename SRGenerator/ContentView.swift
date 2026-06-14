import SwiftUI

struct ContentView: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "person.text.rectangle")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text("SRGenerator")
                .font(.largeTitle.weight(.semibold))
            Text("Shadowrun Character Generator")
                .foregroundStyle(.secondary)
        }
        .frame(minWidth: 640, minHeight: 420)
        .padding()
    }
}

#Preview {
    ContentView()
}
