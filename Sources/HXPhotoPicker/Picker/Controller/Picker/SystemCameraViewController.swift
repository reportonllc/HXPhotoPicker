//
//  SystemCameraViewController.swift
//  HXPhotoPicker
//
//  Patch no invasivo para UIImagePickerController editor nativo
//  Corrige barras negras en fotos landscape sin alterar comportamiento original.
//
//  Compatible iOS 15 / 16 / 17
//

import UIKit

class SystemCameraViewController: UIImagePickerController {

    override func viewDidLoad() {
        super.viewDidLoad()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(didTakePictures),
            name: NSNotification.Name(
                rawValue: "_UIImagePickerControllerUserDidCaptureItem"
            ),
            object: nil
        )
    }

    @objc func didTakePictures() {
        guard let vc = topViewController else { return }

        // esperar layout interno de Apple
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            self.layoutEditView(view: vc.view)
        }
    }

    // MARK: - Main Patch

    private func layoutEditView(view: UIView) {

        var imageScrollView: UIScrollView?

        getSubviewsOfView(v: view).forEach { subView in

            let className = NSStringFromClass(subView.classForCoder)

            // Expandir overlay crop al tamaño completo
            if className == "PLCropOverlayCropView" {
                if let bounds = subView.superview?.bounds {
                    subView.frame = bounds
                }
            }

            // Scroll interno del editor Apple
            if subView is UIScrollView,
               className == "PLImageScrollView" {

                let isFirstDetection = imageScrollView == nil
                imageScrollView = subView as? UIScrollView

                guard let scrollView = imageScrollView else { return }

                patchScrollView(
                    scrollView,
                    firstDetection: isFirstDetection
                )
            }
        }
    }

    // MARK: - Smart Patch

    private func patchScrollView(
        _ scrollView: UIScrollView,
        firstDetection: Bool
    ) {

        let cropSize = scrollView.bounds.size
        let contentSize = scrollView.contentSize

        guard cropSize.width > 0,
              cropSize.height > 0,
              contentSize.width > 0,
              contentSize.height > 0 else { return }

        let isLandscape = contentSize.width > contentSize.height

        if isLandscape {

            patchLandscape(scrollView)

        } else {

            patchPortrait(
                scrollView,
                cropSize: cropSize,
                contentSize: contentSize,
                firstDetection: firstDetection
            )
        }
    }

    // MARK: - Landscape Fix

    private func patchLandscape(_ scrollView: UIScrollView) {
        DispatchQueue.main.async {
            // 1. Buscamos el cuadro de recorte (el cuadrado blanco de iOS)
            guard let cropView = self.findCropView(from: self.view),
                  let imageView = self.findImageView(inside: scrollView),
                  let image = imageView.image else { return }

            let imageSize = image.size
            // El cuadro de iOS es cuadrado, así que width o height nos sirven
            let cropSquareSide = cropView.frame.width

            guard imageSize.height > 0, cropSquareSide > 0 else { return }

            /**
             * Lógica de Aspect Fill para Landscape en un Cuadrado:
             * Para que no haya barras negras, la altura de la imagen debe
             * coincidir con la altura del cuadrado.
             */
            let fillZoom = cropSquareSide / imageSize.height

            // Aplicamos el zoom
            scrollView.minimumZoomScale = fillZoom
            scrollView.zoomScale = fillZoom
            scrollView.maximumZoomScale = fillZoom * 4

            // 2. Centramos la imagen horizontalmente
            // (La foto es más ancha que el cuadrado, así que cortamos los lados)
            let scaledWidth = imageSize.width * fillZoom
            let offsetX = (scaledWidth - cropSquareSide) / 2

            // Reset de insets y ajuste de posición
            scrollView.contentInset = .zero
            scrollView.contentOffset = CGPoint(x: offsetX, y: 0)
            
            // Forzamos un layout para asegurar que los cambios visuales se apliquen
            scrollView.setNeedsLayout()
            scrollView.layoutIfNeeded()
        }
    }
    
    private func findCropView(from view: UIView) -> UIView? {

        for sub in getSubviewsOfView(v: view) {
            let name = NSStringFromClass(sub.classForCoder)

            if name == "PLCropOverlayCropView" {
                return sub
            }
        }

        return nil
    }

    // MARK: - Portrait Original Behavior

    private func patchPortrait(
        _ scrollView: UIScrollView,
        cropSize: CGSize,
        contentSize: CGSize,
        firstDetection: Bool
    ) {

        let inset =
            abs(cropSize.width - cropSize.height) * 0.5

        scrollView.contentInset = UIEdgeInsets(
            top: inset,
            left: 0,
            bottom: inset,
            right: 0
        )

        // Mantener comportamiento original
        if firstDetection,
           contentSize.height > contentSize.width {

            let offset =
                round(
                    (contentSize.height - contentSize.width)
                    * 0.5 - inset
                )

            scrollView.contentOffset = CGPoint(
                x: scrollView.contentOffset.x,
                y: offset
            )
        }
    }

    // MARK: - Helpers

    private func findImageView(
        inside view: UIView
    ) -> UIImageView? {

        for sub in getSubviewsOfView(v: view) {
            if let imageView = sub as? UIImageView {
                return imageView
            }
        }

        return nil
    }

    private func getSubviewsOfView(v: UIView) -> [UIView] {

        var all: [UIView] = [v]

        for sub in v.subviews {
            all.append(contentsOf: getSubviewsOfView(v: sub))
        }

        return all
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }
}
