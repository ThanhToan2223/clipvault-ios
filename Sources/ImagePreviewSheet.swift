import SwiftUI
import UIKit

struct ImagePreviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    let item: ClipItem
    let image: UIImage
    let onCopyImage: () -> Void

    @State private var isShowingShare = false

    var body: some View {
        NavigationView {
            ZStack {
                VaultTheme.bgDark
                    .ignoresSafeArea()

                VStack(spacing: 16) {
                    Spacer()

                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .padding(.horizontal, 16)

                    Spacer()

                    HStack(spacing: 12) {
                        Button {
                            onCopyImage()
                            dismiss()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "doc.on.doc.fill")
                                Text("Sao chép ảnh")
                            }
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(
                                LinearGradient(
                                    colors: [VaultTheme.blue, VaultTheme.indigo],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }

                        Button {
                            isShowingShare = true
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "square.and.arrow.up")
                                Text("Chia sẻ")
                            }
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 13)
                            .background(VaultTheme.surfaceDark)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
                }
            }
            .navigationTitle(item.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Đóng") { dismiss() }
                }
            }
            .sheet(isPresented: $isShowingShare) {
                ShareSheet(activityItems: [image])
            }
        }
        .navigationViewStyle(.stack)
        .preferredColorScheme(.dark)
    }
}
