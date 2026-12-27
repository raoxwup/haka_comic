import 'package:flutter_test/flutter_test.dart';
import 'package:haka_comic/network/models.dart';
import 'package:haka_comic/network/utils.dart';

void main() {
  final image = ImageDetail(
    fileServer: 'https://storage1.picacomic.com/',
    path: 'm/v1/example/original.webp',
    originalName: '01.jpg',
  );

  for (final api in Api.values) {
    test('download uses ${api.name} without initializing AppConf', () {
      expect(
        image.getIsolateDownloadUrl(api),
        'https://storage1.${api.imageUrl}/static/m/v1/example/original.webp',
      );
    });
  }

  test('retrying with a different route reuses the saved image metadata', () {
    final saved = ImageDetail.fromJson(image.toJson());
    expect(
      Uri.parse(saved.getIsolateDownloadUrl(Api.go2778)).host,
      'storage1.go2778.com',
    );
    expect(
      Uri.parse(saved.getIsolateDownloadUrl(Api.part26art)).host,
      'storage1.part26.art',
    );
    expect(saved.getIsolateDownloadUrl(Api.picacomic), image.directUrl);
    expect(saved.cacheKey, image.cacheKey);
  });

  test('a route only rewrites the image server domain', () {
    final external = ImageDetail(
      fileServer: 'https://other.example/static/',
      path: 'picacomic.com/a.webp',
      originalName: 'a.webp',
    );
    expect(external.getIsolateDownloadUrl(Api.part26art), external.directUrl);
  });
}
