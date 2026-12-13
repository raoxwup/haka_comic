import 'package:flutter_test/flutter_test.dart';
import 'package:haka_comic/network/models.dart';
import 'package:haka_comic/views/mine/profile.dart';
import 'package:haka_comic/widgets/ui_image.dart';
import 'package:material_ui/material_ui.dart';

const _defaultAvatar = {
  'fileServer': '',
  'path': 'pica-build44-default-avatar.png',
};

void main() {
  testWidgets(
    'profile with the server default avatar keeps the user and punch status',
    (tester) async {
      final response = BaseResponse<UserProfileResponse>.fromJson({
        'code': 200,
        'message': 'success',
        'data': {
          'user': {
            '_id': 'test-user',
            'avatar': _defaultAvatar,
            'name': 'Test',
            'isPunched': false,
            'characters': [],
          },
        },
      }, (data) => UserProfileResponse.fromJson(data));

      final user = response.data.user;
      expect(user.avatar, isNull);
      expect(user.name, 'Test');
      expect(user.isPunched, isFalse);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ProFile(user: user)),
        ),
      );
      expect(find.text('Test'), findsOneWidget);
      expect(
        find.image(const AssetImage('assets/images/user.png')),
        findsOneWidget,
      );
      expect(find.byType(UiImage), findsNothing);
    },
  );

  test('creator with the server default avatar uses the local fallback', () {
    final creator = Creator.fromJson({
      '_id': 'test-creator',
      'avatar': _defaultAvatar,
      'gender': 'f',
      'name': 'Test',
      'level': 1,
      'role': 'knight',
      'characters': [],
    });
    expect(creator.avatar, isNull);
  });

  test('usable avatars do not require an original filename', () {
    const image = {'fileServer': 'https://example.org', 'path': 'a.png'};
    final user = User.fromJson({
      '_id': 'test-user',
      'avatar': image,
      'isPunched': true,
    });
    expect(user.avatar!.directUrl, 'https://example.org/static/a.png');
    expect(user.avatar!.originalName, isEmpty);
    expect(user.isPunched, isTrue);

    final fullImage = {...image, 'originalName': 'photo.png'};
    final withName = User.fromJson({'_id': 'test-user', 'avatar': fullImage});
    expect(withName.avatar!.toJson(), fullImage);
  });

  test('missing or incomplete avatars fall back to the local image', () {
    for (final avatar in [
      null,
      {'path': 'a.png'},
      {'fileServer': 'https://example.org', 'path': '  '},
    ]) {
      expect(
        User.fromJson({'_id': 'test-user', 'avatar': avatar}).avatar,
        isNull,
      );
    }
  });
}
