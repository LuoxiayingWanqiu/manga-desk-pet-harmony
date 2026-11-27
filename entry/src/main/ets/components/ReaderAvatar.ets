@Component
export struct ReaderAvatar {
  build() {
    Image($r('app.media.anuo'))
      .width(96)
      .height(128)
      .objectFit(ImageFit.Cover)
  }
}
