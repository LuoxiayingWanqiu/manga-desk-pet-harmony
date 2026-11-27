@Component
export struct ReaderAvatar {
  build() {
    Image($r('app.media.anuo'))
      .width(60)
      .height(80)
      .objectFit(ImageFit.Cover)
  }
}
