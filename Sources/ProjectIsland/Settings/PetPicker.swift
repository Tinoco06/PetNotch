import SwiftUI

/// Elige mascota viendo cómo es cada una.
struct PetPicker: View {
    let pet: PetHost
    /// Se dibujan al abrir Ajustes y se sueltan al cerrarla.
    @State private var portraits: [PetBreed.ID: CGImage] = [:]

    var body: some View {
        HStack(spacing: 8) {
            ForEach(pet.breeds) { breed in
                let isChosen = breed == pet.breed
                Button { pet.breed = breed } label: {
                    VStack(spacing: 6) {
                        portrait(of: breed)
                        Text(breed.name)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(.quaternary.opacity(isChosen ? 1 : 0.4), in: .rect(cornerRadius: 8))
                    .overlay {
                        RoundedRectangle(cornerRadius: 8).strokeBorder(.tint, lineWidth: isChosen ? 2 : 0)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isChosen ? .isSelected : [])
            }
        }
        .onAppear {
            for breed in pet.breeds { portraits[breed.id] = PetAssetManager.portrait(of: breed) }
        }
    }

    /// Dos puntos por píxel: a otra escala se vería borroso.
    private func portrait(of breed: PetBreed) -> some View {
        ZStack(alignment: .bottom) {
            Color.clear.frame(height: 40)
            if let image = portraits[breed.id] {
                Image(decorative: image, scale: 0.5).interpolation(.none)
            }
        }
    }
}
