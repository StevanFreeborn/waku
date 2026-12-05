#include <gtest/gtest.h>

#include <QFile>
#include <QTemporaryDir>
#include <QVariantMap>

#include "features/keymap/qml/keymap_service.h"

namespace waku::keymap {
namespace {

TEST(KeymapServiceTest, LoadsSectionsBindingsAndIssues) {
  QTemporaryDir dir;
  ASSERT_TRUE(dir.isValid());

  const QString path = dir.filePath(QStringLiteral("keys.conf"));
  {
    QFile f(path);
    ASSERT_TRUE(f.open(QIODevice::WriteOnly | QIODevice::Text));
    f.write(
        ".shell cmd\n"
        "# Apps\n"
        "alt + t : start \"\" wt\n"
        "alt + oem_2 : wakuc surface toggle keybinds # toggle\n"
        "bad_line_without_colon\n");
  }

  KeymapService service;
  service.setConfigPath(path);

  EXPECT_TRUE(service.available());
  ASSERT_EQ(service.bindings().size(), 2);
  ASSERT_EQ(service.sections().size(), 1);
  EXPECT_EQ(service.issues().size(), 1);

  const QVariantMap first = service.bindings().at(0).toMap();
  EXPECT_EQ(first.value(QStringLiteral("displayKeys")).toString(), QStringLiteral("Alt + T"));
  EXPECT_EQ(first.value(QStringLiteral("description")).toString(),
            QStringLiteral("New Windows Terminal"));

  const QVariantMap second = service.bindings().at(1).toMap();
  EXPECT_EQ(second.value(QStringLiteral("displayKeys")).toString(), QStringLiteral("Alt + /"));

  const QVariantMap section = service.sections().at(0).toMap();
  EXPECT_EQ(section.value(QStringLiteral("title")).toString(), QStringLiteral("APPS"));
}

}  // namespace
}  // namespace waku::keymap
