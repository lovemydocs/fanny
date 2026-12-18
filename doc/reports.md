<!-- Linked from README.md. Sharing a run with somebody who was not holding the device. -->

# Cucumber reports

**Use Cucumber when a pass/fail result isn't enough.** For example, "the
payment screen never appeared" tells the developer what was missing. A
screenshot showing a sign-in prompt instead tells them what to investigate.
Use JSON for a quick text summary or JUnit for tools that consume XML test
results. Use Cucumber to share step results, failure messages, and
screenshots in one report.

Fanny exports [Cucumber Messages](https://github.com/cucumber/messages) as
`.ndjson`. It generates one feature and scenario per flow and includes
the available before/after PNGs for **failed or blocked** steps. Passing
steps' screenshots stay out of the export. The report describes the
original Fanny run; you do not need to write Gherkin or rerun anything in
Cucumber.

The calls each step made travel too, when
[`FlowTraffic.capture`](host-hooks.md#the-calls-a-step-made) is wired: one
plain-text attachment per step that made one, named `<step-id>-requests.sh`.
Those are not limited to the failed step — a screenshot shows what broke,
while a command can be replayed, and the request *before* the failure is
often the one that explains it.

## Export one flow or a batch

| What to export | Where to find it |
| --- | --- |
| One flow | In the finished HUD, open **View results**, then choose **Cucumber** in the flow's execution header. |
| Flows with results in the current list | Use **Export Cucumber (N)** below the flow list. It respects the active filters, not the **Run All** checkboxes. |
| The batch you just ran | Choose **Export Cucumber** in the **Run All** summary. |

Closing the HUD does not discard the result. `FlowRunArchive` keeps the
latest run or UI batch in memory, screenshots included, so you can reopen
Fanny flow and export it. Save the report before another run replaces it;
`FlowRunArchive.clear()` also drops it.

## Enable export in your app

Register `UiFlowConfig.exportRunFile` to show the Cucumber actions. The
host decides where the file goes: disk, share sheet, or an upload. Without
the hook, **JSON**, **JUnit**, and the other clipboard reports still work.

```dart
UiFlowConfig.configure(
  exportRunFile: (fileName, bytes) async {
    final file = File('${Directory.systemTemp.path}/$fileName');
    await file.writeAsBytes(bytes);
    await Share.shareXFiles([XFile(file.path)]);
  },
);
```

`FlowCucumberReport.forRun` and `.forBatch` are also public for hosts
that want to generate the NDJSON programmatically.

## Read the report in a browser

With Node.js 22 or later, run this once in a scratch directory to install
the [Cucumber HTML Formatter](https://github.com/cucumber/html-formatter)
and its NDJSON reader:

```sh
npm install @cucumber/html-formatter@25.0.1 @cucumber/message-streams@5.0.1
```

From the same directory, replace `your-run.ndjson` with the exported file
path, then open `report.html` in a browser:

```sh
node --input-type=module -e '
import { pipeline } from "node:stream/promises";
import { NdjsonToMessageStream } from "@cucumber/message-streams";
import { CucumberHtmlStream } from "@cucumber/html-formatter";

await pipeline(process.stdin, new NdjsonToMessageStream(),
  new CucumberHtmlStream(), process.stdout);
' < "your-run.ndjson" > report.html
```

Conversion is local. Both files can contain screenshots with app data, and
the recorded commands carry whatever headers the request carried — an
authorization token among them. Review a report before attaching it to a
public issue, and redact in the interceptor if that is a habit you would
rather not rely on.

## Try an intentional failure

The example wires this hook in
[`example/lib/export/`](../example/lib/export/): web downloads the file in
the browser; device builds write it to a temp file.

1. Tap **Automations** in the example and select
   [**Cucumber screenshots (fails on purpose)**](../example/assets/dev_flows/cucumber_failure_demo.json)
   in the **Quality** domain. Tap **Run**, in **Follow** pace.
2. The flow taps **Sign in** with an empty email and deliberately fails an
   assertion. Choose **View results** and open the failed step to compare
   the login screen before and after the validation message.
3. Choose **Cucumber** to export the NDJSON, then convert it to HTML to
   see the screenshots attached to the failed step.

The flow is marked **Manual** so the default, unfiltered **Run All** skips it.

