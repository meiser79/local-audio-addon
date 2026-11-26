# A Home Assistant media_player state, as /api/states returns it, turned into
# what `sendspin-cli input-metadata` takes: a report while it plays or is
# paused on something with a title, the word "clear" otherwise.
#
# $base is Home Assistant's own URL, for the proxied artwork a relative
# entity_picture names; empty drops that artwork, since a player could not
# fetch it. $now is the time in seconds, so a test can fix it.

def epoch: sub("\\.[0-9]+"; "") | sub("\\+00:00$"; "Z") | fromdateiso8601;
def ms: . * 1000 | floor;

.state as $state
| .attributes as $a
| if ($state == "playing" or $state == "paused" or $state == "buffering")
     and (($a.media_title // "") != "") then
    {
      title: $a.media_title,
      artist: $a.media_artist,
      album_artist: $a.media_album_artist,
      album: $a.media_album_name,
      artwork_url: (
        $a.entity_picture
        | if . == null then null
          elif test("^https?://") then .
          elif $base != "" then $base + .
          else null end),
      track: (if ($a.media_track | type) == "number" and $a.media_track >= 1
              then $a.media_track | floor else null end),
      progress: (
        if ($a.media_position | type) == "number" then
          ($state == "playing") as $moving
          | ($a.media_position
             + (if $moving and $a.media_position_updated_at != null
                then [($now - ($a.media_position_updated_at | epoch)), 0] | max
                else 0 end)) as $position
          | (($a.media_duration // 0) | if type == "number" then . else 0 end) as $duration
          | {
              track_progress: (if $duration > 0 then [$position, $duration] | min
                               else $position end | ms),
              track_duration: ($duration | ms),
              playback_speed: (if $moving then 1000 else 0 end)
            }
        else null end)
    }
    | with_entries(select(.value != null))
  else "clear" end
