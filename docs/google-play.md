# Releasing to Google Play

Pushing a `v*` tag runs [`release.yml`](../.github/workflows/release.yml). It tests Petal, builds and signs the APK and app bundle, publishes the GitHub release, and, once enabled, uploads the bundle to Google Play as a **draft on the internal testing track**. You review and roll it out in Play Console.

## Each release

1. Raise `version` in `pubspec.yaml`, for example `0.3.0+1`. The workflow sets the Android version code from its run number, so the part after `+` is ignored.
2. Update `play/whatsnew/whatsnew-en-US` (500 characters maximum).
3. Commit and push to `main`, then push the matching tag: `git tag v0.3.0 && git push origin v0.3.0`.
4. In Play Console, open the draft release, review it, and roll it out. Promote that same release to closed testing and production when ready.

If a bundle was already accepted by Google Play, do not re-run its upload: version codes cannot be reused. Release a new version instead.

## First-time setup

### 1. Create the app and upload the first bundle

Google's API cannot create an app, so the first upload is manual.

1. In [Play Console](https://play.google.com/console), create the app and paste the text from `play/listing/en-US/`. The workflow does not sync listing text.
2. Choose the app signing key **before the first upload**. To let people who installed the GitHub APK update through Google Play, provide the existing Petal signing key as the app signing key. If Google generates a new key, those people must export their data, uninstall, and reinstall; Petal cannot import the export.
3. Push a release tag, open the finished workflow run, and download the `play-bundle` artifact.
4. Unzip it and upload `Petal-Play.aab` to **Internal testing**.

### 2. Connect GitHub

1. Enable the [Google Play Android Developer API](https://console.cloud.google.com/apis/library/androidpublisher.googleapis.com) in a Google Cloud project.
2. Create a service account with no Cloud roles, and download a JSON key.
3. In Play Console, open **Users and permissions**, invite the service account's email, and give it access to Petal only, with permission to release to testing tracks.
4. Create the protected environment, limited to release tags, then add the key and turn uploads on:

```sh
gh api -X PUT repos/Bryan-Cee/petal/environments/google-play \
  -F 'deployment_branch_policy[protected_branches]=false' \
  -F 'deployment_branch_policy[custom_branch_policies]=true'
gh api -X POST repos/Bryan-Cee/petal/environments/google-play/deployment-branch-policies \
  -f name='v*' -f type=tag
gh secret set PLAY_SERVICE_ACCOUNT_JSON --env google-play --repo Bryan-Cee/petal < /path/to/key.json
gh variable set PLAY_UPLOAD --body true --repo Bryan-Cee/petal
```

Delete the downloaded key file afterwards. Never commit it.

### Optional settings

| Repository variable | Default | Use |
| --- | --- | --- |
| `PLAY_TRACK` | `internal` | Upload to another track, such as `alpha` (closed testing) |
| `PLAY_STATUS` | `draft` | Set to `completed` to roll out without a manual step, once Google has published the app |

## Before production

- [ ] Add the privacy policy URL, `https://iamcee.com/petal/privacy/`, in Play Console. The app links to the same page from **Cycle settings**.
- [ ] Complete the [Health apps declaration](https://support.google.com/googleplay/android-developer/answer/14738291) and select **Period Tracking**.
- [ ] Complete Data safety, content rating, target audience, and ads declarations. Petal does not send data off the device; exports happen only when the user chooses.
- [ ] Upload the icon, feature graphic, and phone screenshots from `play/listing/en-US/images/`.
- [ ] Check account requirements. Personal accounts created after November 13, 2023 need a [closed test](https://support.google.com/googleplay/android-developer/answer/14151465) with at least 12 testers opted in for 14 consecutive days. Google also requires [organization accounts](https://support.google.com/googleplay/android-developer/answer/13634885) for some health apps; ask Play support whether that includes Petal.
