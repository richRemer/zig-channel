const std = @import("std");
const Channel = @import("channel").Channel;
const log = std.log;

pub fn main() void {
    run() catch |err| {
        log.err("{t}", .{err});
        std.process.exit(1);
    };

    std.process.exit(0);
}

fn run() !void {
    var ch: Channel(u4) = .{};

    _ = try std.Thread.spawn(.{}, genvals, .{&ch});
    const sink = try std.Thread.spawn(.{}, waitfor, .{ &ch, 11 });

    sink.join();
}

fn genvals(ch: *Channel(u4)) void {
    while (true) {
        const value = std.crypto.random.int(u4);
        ch.send(value);
        std.Thread.sleep(100);
    }
}

fn waitfor(ch: *Channel(u4), val: u4) void {
    while (ch.receive() != val) {
        // waiting for values to match
    }
}
