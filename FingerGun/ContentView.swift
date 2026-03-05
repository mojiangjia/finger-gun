import SwiftUI

struct ContentView: View {
    var body: some View {
        ZStack {
            CameraViewRepresentable()
                .ignoresSafeArea()

            VStack {
                Spacer()
                HintBanner()
                    .padding(.bottom, 48)
            }
        }
    }
}

private struct HintBanner: View {
    @State private var visible = true

    var body: some View {
        if visible {
            Text("Point your index finger and raise your thumb")
                .font(.footnote.bold())
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(.black.opacity(0.55))
                .clipShape(Capsule())
                .onAppear {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
                        withAnimation { visible = false }
                    }
                }
        }
    }
}

struct CameraViewRepresentable: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> CameraHandViewController {
        CameraHandViewController()
    }
    func updateUIViewController(_ uiViewController: CameraHandViewController, context: Context) {}
}
