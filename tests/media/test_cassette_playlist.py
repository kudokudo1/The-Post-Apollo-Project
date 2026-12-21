"""Synthetic exact-owner fixtures; no access to any real cassette or media."""

from pathlib import Path
import sqlite3
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/media"))
from cassette_playlist import CassettePlaylist, Folder, PlaylistEntry, WavTrack


class TestCassettePlaylist(unittest.TestCase):
    def test_append_reference_to_exact_folder_and_survive_restart(self):
        tape_a, tape_b, a_reissued, lost, take, indexed, alias, video, blank = (
            object() for _ in range(9)
        )
        tape_map = {tape_a: Folder("folder-a"), a_reissued: Folder("folder-a"),
                    tape_b: Folder("folder-b")}
        take_track = WavTrack("recorder", "take-1", "file-a", label="My take")
        indexed_track = WavTrack("library", "album/piece.wav", "file-b")
        discs = {
            take: take_track, indexed: indexed_track,
            alias: WavTrack("library", "album/alias.wav", "file-a"),
            video: WavTrack("library", "album/movie.mp4", "file-c", "mp4"),
        }

        refs = {(track.owner, track.reference): track for track in discs.values()}
        def resolve_reference(owner, reference):
            return refs.get((owner, reference))

        with tempfile.TemporaryDirectory() as directory:
            db_path = Path(directory) / "private.sqlite"
            with sqlite3.connect(db_path) as db:
                store = CassettePlaylist(db, tape_map.get, discs.get, resolve_reference)
                self.assertEqual(store.append(tape_a, take), "added")
                self.assertEqual(store.append(tape_a, alias), "already-listed")
                self.assertEqual(store.append(tape_a, indexed), "added")
                self.assertEqual(store.append(tape_a, take), "already-listed")
                self.assertEqual(store.append(tape_b, take), "added")
                self.assertEqual(store.append(lost, take), "cassette-unverified")
                self.assertEqual(store.append(tape_a, blank), "disc-unverified")
                self.assertEqual(store.append(tape_a, video), "disc-unverified")
                del discs[take]
                del refs[(take_track.owner, take_track.reference)]
                self.assertEqual(store.append(tape_b, take), "disc-unverified")
            with sqlite3.connect(db_path) as db:
                store = CassettePlaylist(db, tape_map.get, discs.get, resolve_reference)
                self.assertEqual(store.entries(a_reissued),
                                 (PlaylistEntry(take_track, False),
                                  PlaylistEntry(indexed_track, True)))
                self.assertEqual(store.entries(tape_b),
                                 (PlaylistEntry(take_track, False),))
                # Reuse of the same owner reference for a different file must
                # not silently make the original entry playable again.
                refs[(take_track.owner, take_track.reference)] = WavTrack(
                    take_track.owner, take_track.reference, "different-file"
                )
                self.assertEqual(store.entries(tape_b),
                                 (PlaylistEntry(take_track, False),))
                self.assertIsNone(store.entries(lost))
            self.assertEqual(list(Path(directory).iterdir()), [db_path])


if __name__ == "__main__":
    unittest.main()
