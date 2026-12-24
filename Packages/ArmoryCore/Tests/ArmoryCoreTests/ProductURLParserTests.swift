import XCTest
@testable import ArmoryCore

final class ProductURLParserTests: XCTestCase {
    func testParseArcteryxJSONLD() {
        let html = """
        <!doctype html>
        <html>
        <head>
          <title>Beta LT Jacket Men's | Arc'teryx</title>
          <meta property="og:image" content="https://images.arcteryx.com/beta-lt.jpg" />
          <script type="application/ld+json">
          {
            "@context": "https://schema.org",
            "@type": "Product",
            "name": "Beta LT Jacket",
            "sku": "X000007126",
            "brand": { "@type": "Brand", "name": "Arc'teryx" },
            "color": "Black",
            "description": "Versatile, lightweight 3L GORE-TEX shell for mountain storms.",
            "image": ["https://images.arcteryx.com/beta-lt-main.jpg"],
            "offers": {
              "@type": "Offer",
              "price": "450.00",
              "priceCurrency": "USD"
            }
          }
          </script>
        </head>
        <body></body>
        </html>
        """
        let url = URL(string: "https://arcteryx.com/us/en/shop/mens/beta-lt-jacket")!
        let draft = ProductURLParser.parse(html: html, url: url)

        XCTAssertEqual(draft.brand, "Arc'teryx 始祖鸟")
        XCTAssertEqual(draft.title, "Beta LT Jacket")
        XCTAssertEqual(draft.price, 450.0)
        XCTAssertEqual(draft.currency, .USD)
        XCTAssertEqual(draft.suggestedItem.slot, .shell)
        XCTAssertEqual(draft.suggestedItem.rarity, .legendary)
        XCTAssertEqual(draft.suggestedItem.material, .goreTex)
        XCTAssertEqual(draft.imageURL, "https://images.arcteryx.com/beta-lt-main.jpg")
        XCTAssertGreaterThanOrEqual(draft.suggestedItem.stats.waterproof, 90)
    }

    func testParseOpenGraphFallback() {
        let html = """
        <html><head>
          <meta property="og:title" content="Men's Better Sweater Fleece Jacket - Patagonia" />
          <meta property="og:description" content="Warm knitted polyester fleece midlayer in Olive." />
          <meta property="product:price:amount" content="159" />
          <meta property="product:price:currency" content="USD" />
          <meta property="og:image" content="//cdn.example.com/sweater.jpg" />
        </head></html>
        """
        let url = URL(string: "https://www.patagonia.com/product/better-sweater-fleece/25523.html")!
        let draft = ProductURLParser.parse(html: html, url: url)

        XCTAssertEqual(draft.suggestedItem.slot, .mid)
        XCTAssertEqual(draft.suggestedItem.material, .fleece)
        XCTAssertEqual(draft.price, 159)
        XCTAssertEqual(draft.imageURL, "https://cdn.example.com/sweater.jpg")
        XCTAssertEqual(draft.suggestedItem.primaryColor.name, "军绿橄榄")
    }

    func testParsePastedChineseText() {
        let text = """
        始祖鸟 Atom Hoody 男子棉服 鼠尾草绿
        价格：¥2800
        Coreloft 保暖填充，轻量化可打包，DWR 防泼水。
        """
        let draft = ProductURLParser.parsePastedText(text)
        XCTAssertEqual(draft.price, 2800)
        XCTAssertEqual(draft.currency, .CNY)
        XCTAssertEqual(draft.suggestedItem.brand, "Arc'teryx 始祖鸟")
        XCTAssertEqual(draft.suggestedItem.primaryColor.name, "鼠尾草绿")
        XCTAssertTrue(draft.extractionSource.contains("装备百科"))
    }

    func testParseArcteryxNextDataColourQueryParam() {
        let html = ##"""
        <html><head>
          <meta property="og:title" content="Gamma MX连帽衣 男装" />
          <script id="__NEXT_DATA__" type="application/json">
          {
            "props": {
              "pageProps": {
                "product": {
                  "id": "X000008485",
                  "name": "Gamma MX Hoody",
                  "price": 400,
                  "currencyCode": "USD",
                  "selectedColourId": "6919",
                  "weight": { "value": "585g / 1 lb 4.6 oz" },
                  "colourOptions": [
                    {
                      "id": "6919",
                      "hexCode": "#24312D",
                      "heroImage": { "image": { "alt": "Dark Jade", "url": "https://images.arcteryx.com/dark-jade.jpg" } }
                    },
                    {
                      "id": "773",
                      "hexCode": "#2A3137",
                      "heroImage": { "image": { "alt": "Black Sapphire II", "url": "https://images.arcteryx.com/black-sapphire-ii.jpg" } }
                    }
                  ]
                }
              }
            }
          }
          </script>
        </head></html>
        """##
        let url = URL(string: "https://arcteryx.com/us/zh/shop/mens/gamma-mx-hoody-8485?colour=773")!
        let draft = ProductURLParser.parse(html: html, url: url)

        XCTAssertEqual(draft.suggestedItem.primaryColor.name, "Black Sapphire II")
        XCTAssertEqual(draft.suggestedItem.primaryColor.hex, "#2A3137")
        XCTAssertEqual(draft.suggestedItem.remoteImageURL, "https://images.arcteryx.com/black-sapphire-ii.jpg")
        // 合并了官网 2 个现款色 + 本地百科的历史色，总数应大于等于 2 且包含历史色
        XCTAssertGreaterThanOrEqual(draft.suggestedItem.officialColors?.count ?? 0, 2)
        XCTAssertTrue(draft.suggestedItem.officialColors?.contains(where: { $0.isHistoric }) == true)
        XCTAssertEqual(draft.suggestedItem.weightGrams, 585)
    }
}
