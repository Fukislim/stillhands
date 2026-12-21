# Teardown

What this project creates outside the repository, and how to remove it.

| What | Created by | Remove with |
|---|---|---|
| GitHub release `face-model-1` in `fukislim/stillhands`, with `FaceModel.mlpackage.zip` and `FaceModel-LICENSE.txt` | the command under "Releasing" in the README | `gh release delete face-model-1 --cleanup-tag --yes` |

Deleting `face-model-1` breaks face unlock setup in every released version. Faces already set up keep working.
