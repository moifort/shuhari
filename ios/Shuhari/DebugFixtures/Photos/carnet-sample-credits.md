# Debug sample photos

The `carnet-sample-*.jpg` pictures illustrate the debug fixtures and the DebugGallery
screens only. `EXCLUDED_SOURCE_FILE_NAMES = "carnet-sample-*"` keeps them out of every
Release build, so none ships in the App Store app.

The first eleven pictures are embedded in the approved Carnet board under their numeric
IDs. The board does not record their authors. The final four and the two editorial photos
below were sourced from the Pexels image CDN at
`https://images.pexels.com/photos/{id}/pexels-photo-{id}.jpeg`.

| File                       | Fixture                                 |
| -------------------------- | --------------------------------------- |
| carnet-sample-9501561.jpg  | Espresso Guji                           |
| carnet-sample-10540803.jpg | V60 de Colombie                         |
| carnet-sample-30119453.jpg | Flat white                              |
| carnet-sample-26651107.jpg | Sítio Boa Vista                         |
| carnet-sample-8742029.jpg  | V60 Yirgacheffe                         |
| carnet-sample-35159881.jpg | Cappuccino                              |
| carnet-sample-34511608.jpg | Ravioles aux champignons / Pâte fraîche |
| carnet-sample-5852247.jpg  | Quiche aux légumes                      |
| carnet-sample-28442559.jpg | Risotto aux cèpes                       |
| carnet-sample-37271781.jpg | Tarte aux herbes                        |
| carnet-sample-7883782.jpg  | Risotto au parmesan                     |
| carnet-sample-8738014.jpg  | Velouté de petits pois                  |
| carnet-sample-15716028.jpg | Saumon au sésame                        |
| carnet-sample-36183209.jpg | Mi-cuit au chocolat                     |
| carnet-sample-32981292.jpg | Tomates                                 |

## Editorial photos

These two files in `Shared/Carnet/Photos` ship in Release. Neither is used as a fallback
for a user's missing recipe cover.

| File                                                          | Screen  |
| ------------------------------------------------------------- | ------- |
| [carnet-24206109.jpg](https://www.pexels.com/photo/24206109/) | Sign in |
| [carnet-37174478.jpg](https://www.pexels.com/photo/37174478/) | Premium |
