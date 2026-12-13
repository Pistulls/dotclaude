# draw.io diagrams for architecture design

## Making the file

Use whichever you have, in this order:

1. **A draw.io MCP server** (tools such as `search_shapes`, `get_drawio_reference`, `create_drawio_file`): look up shape styles, for example AWS icons, before writing cells.
2. **Generate the XML with a short script** when a page has many cells or will be regenerated as decisions change. Keep the script outside the repo (scratch space), and regenerate rather than hand-edit.

A `.drawio` file is plain XML: one `<diagram name="...">` per page (`Full`, `Stack`, `Shape`), each with an `mxGraphModel`. Every page's `<root>` starts with exactly one `<mxCell id="0"/>` and one `<mxCell id="1" parent="0"/>`. When copying cells between pages or files, don't copy these twice: duplicate ids make the export blank.

### Useful AWS styles (draw.io aws4 library)

| Element | Style fragment |
|---|---|
| Service icon | `shape=mxgraph.aws4.resourceIcon;resIcon=mxgraph.aws4.<name>;` with `<name>` such as `cloudfront`, `s3`, `ec2`, `ecr`, `systems_manager`, `cloud_map` |
| Users | `shape=mxgraph.aws4.users;` |
| Account, VPC, subnet group | `shape=mxgraph.aws4.group;grIcon=mxgraph.aws4.<group_aws_cloud_alt \| group_vpc2 \| group_security_group>;` |
| Dashed (open, example) | `dashed=1;dashPattern=6 4;` |

Check unfamiliar `resIcon` names with `search_shapes` or by rendering: an unknown name renders as an empty square (for example `simple_storage_service` is wrong; `s3` is right).

### Linking a box to its area (diagrams built from the level below)

Wrap the cell in a `UserObject` with a `link`:

```xml
<UserObject label="&lt;b&gt;Web front end&lt;/b&gt;" link="frontend/README.md" id="ov-web">
  <mxCell style="rounded=1;whiteSpace=wrap;html=1;" vertex="1" parent="1">
    <mxGeometry x="250" y="120" width="260" height="130" as="geometry"/>
  </mxCell>
</UserObject>
```

The link works when the `.drawio` is opened, not in the exported SVG.

## Exporting

draw.io desktop CLI (macOS path shown):

```bash
DRAWIO=/Applications/draw.io.app/Contents/MacOS/draw.io
# SVG with the diagram embedded (-e), so the image also opens in draw.io
"$DRAWIO" -x -f svg -e -b 10 -p 1 -o Design/images/frontend-full.svg  Design/frontend/frontend.drawio
"$DRAWIO" -x -f svg -e -b 10 -p 2 -o Design/images/frontend-stack.svg Design/frontend/frontend.drawio
"$DRAWIO" -x -f svg -e -b 10 -p 3 -o Design/images/frontend-shape.svg Design/frontend/frontend.drawio
```

- `-p` is the 1-based page number: 1 Full, 2 Stack, 3 Shape. Name each image `<area>-<page>.svg` with the page name in lower case (`architecture-full.svg` for the top level).
- Re-export in the same commit as the `.drawio` change.

## Checking the render

Before committing, export a PNG to scratch space and look at it:

```bash
"$DRAWIO" -x -f png -b 10 -p 1 -o /tmp/full.png Design/frontend/frontend.drawio
```

Look for: labels overlapping lines or other labels, edges crossing icons, text overflowing boxes, empty icons, and a tiny (for example 22x22) image, which means the XML didn't parse.

## Gotchas

- If the user has the `.drawio` open in the draw.io app, saving there overwrites a regenerated file. Tell them to reopen it after you regenerate.
- draw.io writes `.$<name>.drawio.bkp` backups next to open files: ignore `*.bkp` in `.gitignore`.
