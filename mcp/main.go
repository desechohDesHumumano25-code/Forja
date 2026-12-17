package main

import (
	"bufio"
	"bytes"
	"crypto/rand"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"image"
	"image/color"
	"image/gif"
	"image/png"
	"os"
	"path/filepath"
	"strings"
	"time"
)

type M = map[string]any

func main() {
	if len(os.Args) != 3 || os.Args[1] != "--mcp" {
		fmt.Fprintln(os.Stderr, "Uso: ForjaMCP --mcp <directorio>")
		os.Exit(2)
	}
	stdio()
}
func list() []M {
	a := []M{}
	for _, s := range []string{"get_rig_info|Read current rig, dimensions, poses and rotation_modes by bone", "set_rotation_mode|Set the rotation algorithm of one zero-based bone across all cycles. 0 Auto, 1 Exacta, 2 Directa, 3 Nitida, 4 Fina, 5 Estable, 6 Curva", "set_keyframes|Update bones by zero-based bone id and 1-based frame. Local absolute x,y,rotation degrees or dX,dY,dGiro relative to frame 1. solo:1 keeps children in place. Replaces intermediate keys on each targeted channel. Uses shortest rotation. Extends to the last requested frame up to 600 without changing FPS.", "apply_palette_and_clean|Enable cleanup on the active project (undoable), then return a PNG preview; affects subsequent exports.", "render_frame|Preview PNG, frame starts at 1", "render_preview_gif|Preview animated GIF", "export_godot_pack|Save Godot SpriteFrames, scene, PNG sheet, mask and JSON in a new folder in the local Forja data folder"} {
		v := strings.Split(s, "|")
		p := M{}
		schema := M{"type": "object", "properties": p, "additionalProperties": false}
		if v[0] == "export_godot_pack" {
			p["action"] = M{"type": "string", "maxLength": 128, "description": "Optional custom export label. Omit for active cycle name and number."}
		}
		if v[0] == "render_frame" || v[0] == "apply_palette_and_clean" {
			p["frame"] = M{"type": "integer", "minimum": 1, "maximum": 600}
		}
		if v[0] == "set_rotation_mode" {
			p["bone"] = M{"type": "integer", "minimum": 0, "maximum": 63}
			p["rotation_mode"] = M{"type": "integer", "minimum": 0, "maximum": 6}
			schema["required"] = []string{"bone", "rotation_mode"}
		}
		if v[0] == "set_keyframes" {
			p["keys"] = M{"type": "array", "items": M{"type": "object", "required": []string{"bone", "frame"}, "properties": M{"bone": M{"type": "integer"}, "frame": M{"type": "integer"}, "x": M{"type": "number"}, "y": M{"type": "number"}, "rotation": M{"type": "number"}, "dX": M{"type": "number"}, "dY": M{"type": "number"}, "dGiro": M{"type": "number"}, "solo": M{"type": "integer", "enum": []int{0, 1}}, "anclar_hijos": M{"type": "integer", "enum": []int{0, 1}}, "depth": M{"type": "integer"}, "flip": M{"type": "boolean"}, "easing": M{"type": "string", "enum": []string{"linear", "smooth", "hold", "in", "out"}}}}}
			schema["required"] = []string{"keys"}
		}
		a = append(a, M{"name": v[0], "description": v[1], "inputSchema": schema})
	}
	return a
}

func call(input json.RawMessage) (M, error) {
	if len(os.Args) != 3 {
		return nil, fmt.Errorf("Usá mcp_forja.json de Forja Desktop")
	}
	dir := filepath.Clean(os.Args[2])
	session, e := os.ReadFile(filepath.Join(dir, "sesion.txt"))
	if e != nil {
		return nil, e
	}
	b := make([]byte, 16)
	if _, e = rand.Read(b); e != nil {
		return nil, e
	}
	name := hex.EncodeToString(b)
	req := filepath.Join(dir, name+".req")
	response := filepath.Join(dir, name+".res")
	if len(session) != 32 {
		return nil, fmt.Errorf("Sesión inválida")
	}
	var q M
	if e = json.Unmarshal(input, &q); e != nil {
		return nil, e
	}
	q["session"] = string(session)
	raw, e := json.Marshal(q)
	if e != nil {
		return nil, e
	}
	if e = os.WriteFile(req+".tmp", raw, 0600); e != nil {
		return nil, e
	}
	defer os.Remove(req + ".tmp")
	if e = os.Rename(req+".tmp", req); e != nil {
		return nil, e
	}
	defer os.Remove(req)
	defer os.Remove(response)
	deadline := time.Now().Add(60 * time.Second)
	var m M
	for {
		data, e := os.ReadFile(response)
		if e == nil {
			if e = json.Unmarshal(data, &m); e != nil {
				return nil, e
			}
			break
		}
		if !os.IsNotExist(e) {
			return nil, e
		}
		if time.Now().After(deadline) {
			return nil, fmt.Errorf("Tiempo agotado tras 60 s. Abrí Forja y verificá la sesión MCP.")
		}
		time.Sleep(60 * time.Millisecond)
	}
	if m["error"] != nil {
		return nil, fmt.Errorf("%v", m["error"])
	}
	if frames, ok := m["gif"].([]any); ok {
		g := gif.GIF{}
		if m["loop"] == false {
			g.LoopCount = -1
		}
		for idx, f := range frames {
			d, e := base64.StdEncoding.DecodeString(fmt.Sprint(f))
			if e != nil {
				return nil, e
			}
			im, e := png.Decode(bytes.NewReader(d))
			if e != nil {
				return nil, e
			}
			p := image.NewPaletted(im.Bounds(), color.Palette{color.Transparent})
			for y := 0; y < im.Bounds().Dy(); y++ {
				for x := 0; x < im.Bounds().Dx(); x++ {
					c := color.NRGBAModel.Convert(im.At(x, y)).(color.NRGBA)
					if c.A == 0 {
						continue
					}
					if len(p.Palette) < 256 && p.Palette[p.Palette.Index(c)] != c {
						p.Palette = append(p.Palette, c)
					}
					p.Set(x, y, c)
				}
			}
			g.Image = append(g.Image, p)
			delay, _ := m["delay"].(float64)
			g.Delay = append(g.Delay, int(float64(idx+1)*delay+0.5)-int(float64(idx)*delay+0.5))
			g.Disposal = append(g.Disposal, gif.DisposalBackground)
		}
		var out bytes.Buffer
		if e = gif.EncodeAll(&out, &g); e != nil {
			return nil, e
		}
		return M{"type": "image", "mimeType": "image/gif", "data": base64.StdEncoding.EncodeToString(out.Bytes())}, nil
	}
	if data, ok := m["png"].(string); ok {
		return M{"type": "image", "mimeType": "image/png", "data": data}, nil
	}
	d, _ := json.Marshal(m)
	return M{"type": "text", "text": string(d)}, nil
}
func stdio() {
	s := bufio.NewScanner(os.Stdin)
	s.Buffer(make([]byte, 65536), 4<<20)
	for s.Scan() {
		var q struct {
			ID     any
			Method string
			Params json.RawMessage
		}
		if json.Unmarshal(s.Bytes(), &q) != nil || q.ID == nil {
			continue
		}
		a := M{"jsonrpc": "2.0", "id": q.ID}
		switch q.Method {
		case "initialize":
			var p struct {
				ProtocolVersion string `json:"protocolVersion"`
			}
			json.Unmarshal(q.Params, &p)
			version := "2025-06-18"
			if p.ProtocolVersion == "2024-11-05" {
				version = p.ProtocolVersion
			}
			a["result"] = M{"protocolVersion": version, "capabilities": M{"tools": M{}}, "serverInfo": M{"name": "forja", "version": "0.9.8-beta.3-mcp"}}
		case "ping":
			a["result"] = M{}
		case "tools/list":
			a["result"] = M{"tools": list()}
		case "tools/call":
			c, e := call(q.Params)
			if e != nil {
				c = M{"type": "text", "text": e.Error()}
			}
			a["result"] = M{"content": []M{c}, "isError": e != nil}
		default:
			a["error"] = M{"code": -32601, "message": "Method not found"}
		}
		json.NewEncoder(os.Stdout).Encode(a)
	}
}
